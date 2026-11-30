import Foundation
import notify

/// Percebe quando o macOS liga o Modo de Jogo (o foguetinho na barra de menus).
///
/// O macOS avisa pela notificação "com.apple.system.game_mode_status_changed" e guarda nela
/// um número: 0 = desligado, outro valor (2, nos testes) = ligado. Não há jeito oficial da Apple
/// para isso, então, se um dia parar de funcionar, o Pulso só deixa de mostrar o cronômetro.
final class ModoJogo {
    private var token: Int32 = NOTIFY_TOKEN_INVALID

    /// Chamado na hora em que o Modo de Jogo liga ou desliga.
    init(aoMudar: @escaping () -> Void) {
        notify_register_dispatch("com.apple.system.game_mode_status_changed", &token, .main) { _ in aoMudar() }
    }

    deinit { if token != NOTIFY_TOKEN_INVALID { notify_cancel(token) } }

    var ligado: Bool {
        guard token != NOTIFY_TOKEN_INVALID else { return false }
        var estado: UInt64 = 0
        notify_get_state(token, &estado)
        return estado != 0
    }
}

/// Tempo de jogo em texto: "4:05" ou "1:02:30".
func textoCronometro(_ segundos: TimeInterval) -> String {
    let s = max(0, Int(segundos))
    let h = s / 3600, m = (s % 3600) / 60, seg = s % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, seg) : String(format: "%d:%02d", m, seg)
}
