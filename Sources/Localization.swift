import Foundation

/// Texto traduzido. A chave é o texto em inglês; se faltar tradução no idioma do usuário,
/// aparece a própria chave (inglês). As tabelas ficam em `Resources/<idioma>.lproj/Localizable.strings`.
func L(_ key: String) -> String {
    NSLocalizedString(key, bundle: .main, comment: "")
}

/// Versão com valores (`%@`, `%d`, `%.1f`), formatados na localidade do usuário.
func L(_ key: String, _ args: CVarArg...) -> String {
    String(format: NSLocalizedString(key, bundle: .main, comment: ""), locale: .autoupdatingCurrent, arguments: args)
}
