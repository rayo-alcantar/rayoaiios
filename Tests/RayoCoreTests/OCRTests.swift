import Testing
import RayoCore

@Test func appliesOnlyAnchoredGlyphCorrectionsAndKeepsPageOrder() {
    let source = "1. Secci6n\n\nT. Ahora vainos a la relaci6n.\nC. Sí."
    let result = OCRReview.apply(source, response: #"""
            {"edits":[
                {"line":3,"original":"vainos","replacement":"vamos"},
                {"line":3,"original":"relaci6n.","replacement":"relación."},
                {"line":1,"original":"Secci6n","replacement":"Sección"}
            ],"uncertain":false}
        """#)
    #expect(result.text == "1. Sección\n\nT. Ahora vamos a la relación.\nC. Sí.")
    #expect(result.needsReview == false)
}

@Test func canRemoveIsolatedNoiseButNotWordsOrMeaningfulSymbols() {
    let source = "___\nSección\n±\n5 ± 1\nERE"
    let result = OCRReview.apply(source, response: #"""
            {"edits":[
                {"line":1,"original":"___","replacement":""},
                {"line":2,"original":"Sección","replacement":""},
                {"line":3,"original":"±","replacement":""},
                {"line":4,"original":"±","replacement":""},
                {"line":5,"original":"ERE","replacement":""}
            ],"uncertain":false}
        """#)
    #expect(result.text == "\nSección\n±\n5 ± 1\nERE")
    #expect(result.needsReview == true)
}

@Test func rejectsInsertionsLargeRewritesPunctuationChangesAndNumberChanges() {
    let source = "Fue una promesa.\n36 días. H6O.\nNo.\nSecci6n"
    let result = OCRReview.apply(source, response: #"""
            {"edits":[
                {"line":1,"original":"Fue","replacement":"Fue una noche horrible"},
                {"line":1,"original":"promesa.","replacement":"promesa!"},
                {"line":2,"original":"36","replacement":"35"},
                {"line":2,"original":"H6O.","replacement":"HóO."},
                {"line":3,"original":"No.","replacement":"Yo."},
                {"line":4,"original":"Secci6n","replacement":"Conclusión"}
            ],"uncertain":false}
        """#)
    #expect(result.text == source)
    #expect(result.needsReview == true)
}

@Test func dropsConflictsAndAmbiguousOrIncorrectAnchors() {
    let source = "relaci6n relaci6n\naccion\nÁrea"
    let result = OCRReview.apply(source, response: #"""
            {"edits":[
                {"line":1,"original":"relaci6n","replacement":"relación"},
                {"line":2,"original":"accion","replacement":"acción"},
                {"line":2,"original":"accion","replacement":"Acción"},
                {"line":3,"original":"área","replacement":"Área"},
                {"line":4,"original":"Área","replacement":"área"}
            ],"uncertain":false}
        """#)
    #expect(result.text == source)
    #expect(result.needsReview == true)
}

@Test func malformedResponse() {
    for response in ["", "[]", "{}", "{edits:[],uncertain:false}"] {
        let result = OCRReview.apply("Secci6n", response: response)
        #expect(result.needsReview)
        #expect(result.text == "Secci6n")
    }
    #expect(OCRReview.hasText("年度報告"))
    #expect(!OCRReview.hasText("�� ±"))
}
