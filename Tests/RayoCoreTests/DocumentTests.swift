import Foundation
import Testing
import RayoCore

@Test func documentReadingOrder() throws {
    let source = #"""
    ```json
    {"idioma":"es","titulo":"Resumen","elementos":[
      {"type":"h2","content":"Resultados"},
      {"type":"table","rows":[["Mes","Total"],["Abril","12,50"]]},
      {"type":"img","alt":"Gráfico con dos barras"}
    ]}
    ```
    """#
    let result = try AccessibleDocument.parse(source)
    #expect(result.elementos[1].lines.last == "Mes: Abril, Total: 12,50")
    #expect(result.text.hasSuffix("Gráfico con dos barras"))
    #expect(throws: Gemini.Failure.empty) {
        try AccessibleDocument.parse(#"{"idioma":"es","titulo":"Vacío","elementos":[]}"#)
    }
}
