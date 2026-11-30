import Foundation
import IOKit
import IOKit.ps

// MARK: - Temperatura (sensores do chip Apple Silicon, via IOHIDEventSystem)

final class Termometro {
    private typealias ClientCreate = @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
    private typealias SetMatching = @convention(c) (AnyObject, CFDictionary) -> Int32
    private typealias CopyServices = @convention(c) (AnyObject) -> Unmanaged<CFArray>?
    private typealias CopyProp = @convention(c) (AnyObject, CFString) -> Unmanaged<CFTypeRef>?
    private typealias CopyEvent = @convention(c) (AnyObject, Int64, Int32, Int64) -> Unmanaged<AnyObject>?
    private typealias GetFloat = @convention(c) (AnyObject, Int32) -> Double

    private var cliente: AnyObject?   // precisa ficar vivo, senão os sensores param de responder
    private var copyEvent: CopyEvent?
    private var getFloat: GetFloat?
    private var cpuSensores: [AnyObject] = []
    private var bateriaSensores: [AnyObject] = []

    init() {
        guard let h = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW),
              let pCreate = dlsym(h, "IOHIDEventSystemClientCreate"),
              let pMatch = dlsym(h, "IOHIDEventSystemClientSetMatching"),
              let pServices = dlsym(h, "IOHIDEventSystemClientCopyServices"),
              let pProp = dlsym(h, "IOHIDServiceClientCopyProperty"),
              let pEvent = dlsym(h, "IOHIDServiceClientCopyEvent"),
              let pFloat = dlsym(h, "IOHIDEventGetFloatValue") else { return }

        let create = unsafeBitCast(pCreate, to: ClientCreate.self)
        let setMatching = unsafeBitCast(pMatch, to: SetMatching.self)
        let copyServices = unsafeBitCast(pServices, to: CopyServices.self)
        let copyProp = unsafeBitCast(pProp, to: CopyProp.self)
        copyEvent = unsafeBitCast(pEvent, to: CopyEvent.self)
        getFloat = unsafeBitCast(pFloat, to: GetFloat.self)

        guard let client = create(kCFAllocatorDefault)?.takeRetainedValue() else { return }
        cliente = client
        _ = setMatching(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        guard let services = copyServices(client)?.takeRetainedValue() as? [AnyObject] else { return }

        for s in services {
            let nome = (copyProp(s, "Product" as CFString)?.takeRetainedValue() as? String) ?? ""
            // pACC = núcleos de desempenho, eACC = núcleos de eficiência
            if nome.hasPrefix("pACC MTR") || nome.hasPrefix("eACC MTR") || nome.hasPrefix("PMU tdie") {
                cpuSensores.append(s)
            } else if nome.hasPrefix("gas gauge battery") {
                bateriaSensores.append(s)
            }
        }
    }

    private func ler(_ sensores: [AnyObject]) -> Double? {
        guard let copyEvent, let getFloat else { return nil }
        let valores = sensores.compactMap { s -> Double? in
            guard let e = copyEvent(s, 15, 0, 0)?.takeRetainedValue() else { return nil }
            let v = getFloat(e, 15 << 16)
            return (v > 5 && v < 130) ? v : nil
        }
        guard !valores.isEmpty else { return nil }
        return valores.max()
    }

    var cpu: Double? { ler(cpuSensores) }
    var bateria: Double? {
        guard let copyEvent, let getFloat else { return nil }
        let v = bateriaSensores.compactMap { s -> Double? in
            guard let e = copyEvent(s, 15, 0, 0)?.takeRetainedValue() else { return nil }
            let t = getFloat(e, 15 << 16)
            return (t > 5 && t < 80) ? t : nil
        }
        return v.isEmpty ? nil : v.reduce(0, +) / Double(v.count)
    }
}

// MARK: - Uso da CPU

final class MedidorCPU {
    private var anterior: [(uso: UInt64, total: UInt64)] = []

    /// Uso de 0 a 100 desde a última leitura.
    func ler() -> Double {
        var numCPUs: natural_t = 0
        var info: processor_info_array_t?
        var numInfo: mach_msg_type_number_t = 0
        guard host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &numCPUs, &info, &numInfo) == KERN_SUCCESS,
              let info else { return 0 }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info),
                          vm_size_t(Int(numInfo) * MemoryLayout<integer_t>.stride))
        }

        var atual: [(uso: UInt64, total: UInt64)] = []
        for i in 0..<Int(numCPUs) {
            let base = i * Int(CPU_STATE_MAX)
            let user = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]))
            let sys = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]))
            let nice = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)]))
            let idle = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)]))
            atual.append((user + sys + nice, user + sys + nice + idle))
        }

        defer { anterior = atual }
        guard anterior.count == atual.count else { return 0 }
        var uso: UInt64 = 0, total: UInt64 = 0
        for (a, b) in zip(atual, anterior) {
            uso &+= a.uso &- b.uso
            total &+= a.total &- b.total
        }
        return total == 0 ? 0 : Double(uso) / Double(total) * 100
    }
}

// MARK: - RAM

struct Memoria {
    var usadaGB: Double
    var totalGB: Double
    var percentual: Double { totalGB == 0 ? 0 : usadaGB / totalGB * 100 }

    static func ler() -> Memoria {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        let total = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
        guard r == KERN_SUCCESS else { return Memoria(usadaGB: 0, totalGB: total) }

        // Mesma conta do Monitor de Atividade: memória de apps + fixa + comprimida
        let pagina = Double(vm_kernel_page_size)
        let apps = Double(stats.internal_page_count) - Double(stats.purgeable_count)
        let usadas = apps + Double(stats.wire_count) + Double(stats.compressor_page_count)
        return Memoria(usadaGB: usadas * pagina / 1_073_741_824, totalGB: total)
    }
}

// MARK: - Bateria

struct Bateria {
    var nivel: Int
    var carregando: Bool
    var naTomada: Bool
    var minutosRestantes: Int?   // até acabar (na bateria) ou até encher (carregando)
    var ciclos: Int?
    var saude: Int?              // % da capacidade original

    static func ler() -> Bateria? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let lista = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }

        for fonte in lista {
            guard let d = IOPSGetPowerSourceDescription(info, fonte)?.takeUnretainedValue() as? [String: Any],
                  (d[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }

            let atual = d[kIOPSCurrentCapacityKey] as? Int ?? 0
            let max = d[kIOPSMaxCapacityKey] as? Int ?? 100
            let carregando = d[kIOPSIsChargingKey] as? Bool ?? false
            let naTomada = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
            let chave = carregando ? kIOPSTimeToFullChargeKey : kIOPSTimeToEmptyKey
            let minutos = (d[chave] as? Int).flatMap { $0 > 0 ? $0 : nil }

            var b = Bateria(nivel: max > 0 ? atual * 100 / max : atual,
                            carregando: carregando, naTomada: naTomada,
                            minutosRestantes: (naTomada && !carregando) ? nil : minutos)
            lerSaude(&b)
            return b
        }
        return nil
    }

    private static func lerSaude(_ b: inout Bateria) {
        let servico = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard servico != 0 else { return }
        defer { IOObjectRelease(servico) }
        func prop(_ k: String) -> Int? {
            IORegistryEntryCreateCFProperty(servico, k as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? Int
        }
        b.ciclos = prop("CycleCount")
        if let maxReal = prop("AppleRawMaxCapacity") ?? prop("NominalChargeCapacity"),
           let projeto = prop("DesignCapacity"), projeto > 0 {
            b.saude = min(100, maxReal * 100 / projeto)
        }
    }
}

extension Memoria {
    /// 1 = normal, 2 = atenção, 4 = crítica (a mesma "pressão" do Monitor de Atividade)
    static func pressao() -> Int {
        var nivel: Int32 = 1
        var tamanho = MemoryLayout<Int32>.size
        sysctlbyname("kern.memorystatus_vm_pressure_level", &nivel, &tamanho, nil, 0)
        return Int(nivel)
    }
}

/// Há quanto tempo o Mac está ligado, em texto curto.
func tempoLigado() -> String {
    let s = Int(ProcessInfo.processInfo.systemUptime)
    let d = s / 86400, h = (s % 86400) / 3600, m = (s % 3600) / 60
    if d > 0 { return "\(d) d \(h) h" }
    if h > 0 { return "\(h) h \(m) min" }
    return "\(m) min"
}

// MARK: - Disco

struct Disco: Identifiable {
    var id: String { nome }
    var nome: String
    var livreGB: Double
    var totalGB: Double
    var usadoPercentual: Double { totalGB == 0 ? 0 : (totalGB - livreGB) / totalGB * 100 }

    /// O disco do Mac e os discos externos conectados. Conta em GB de 1000 MB, como o Finder.
    static func ler() -> [Disco] {
        let chaves: [URLResourceKey] = [.volumeNameKey, .volumeTotalCapacityKey,
                                        .volumeAvailableCapacityForImportantUsageKey,
                                        .volumeAvailableCapacityKey, .volumeIsBrowsableKey]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: chaves,
                                                         options: [.skipHiddenVolumes]) ?? []
        var discos: [Disco] = []
        for url in urls {
            guard let v = try? url.resourceValues(forKeys: Set(chaves)),
                  v.volumeIsBrowsable ?? true,
                  let total = v.volumeTotalCapacity, total > 0 else { continue }
            // O disco do Mac aparece como "/"; os outros ficam em /Volumes.
            guard url.path == "/" || url.path.hasPrefix("/Volumes/") else { continue }
            let livre = v.volumeAvailableCapacityForImportantUsage.map { Double($0) }
                ?? Double(v.volumeAvailableCapacity ?? 0)
            let d = Disco(nome: v.volumeName ?? url.lastPathComponent,
                          livreGB: livre / 1e9, totalGB: Double(total) / 1e9)
            if url.path == "/" { discos.insert(d, at: 0) } else { discos.append(d) }
        }
        return discos
    }
}
