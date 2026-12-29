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

@Test func resumeDocumentWithoutDuplicatePages() throws {
    var progress = try DocumentProgress(pageCount: 9)
    let first = #"{"idioma":"es","titulo":"Informe","elementos":[{"type":"p","content":"Primero"}]}"#
    let later = #"{"idioma":"es","titulo":"Otra página","elementos":[{"type":"p","content":"Segundo"}]}"#
    #expect(progress.next == 0..<4)
    try progress.accept(first, for: 0..<4)
    #expect(throws: Gemini.Failure.empty) { try progress.accept(first, for: 0..<4) }
    #expect(throws: Gemini.Failure.empty) { try progress.accept("", for: 4..<8) }
    #expect(progress.next == 4..<8)
    try progress.accept(later, for: 4..<8)
    #expect(progress.next == 8..<9)
    try progress.accept(later, for: 8..<9)
    #expect(progress.next == nil)
    #expect(progress.document?.titulo == "Informe")
    #expect(progress.document?.elementos.count == 3)
    #expect(progress.document?.elementos[0].content == "Primero")
    #expect(throws: Gemini.Failure.empty) { try DocumentProgress(pageCount: 0) }
}
