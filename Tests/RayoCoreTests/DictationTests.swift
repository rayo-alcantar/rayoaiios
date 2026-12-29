import Testing
import RayoCore

@Test func preserveDraftAndSpeech() throws {
    #expect(try Dictation.combine(draft: "Pregunta:", transcript: " ¿Qué, qué es eso? ") == "Pregunta: ¿Qué, qué es eso?")
    #expect(try Dictation.combine(draft: "Uno\n", transcript: "dos") == "Uno\ndos")
    #expect(try Dictation.combine(draft: "", transcript: "Hola") == "Hola")
}

@Test func rejectSilence() {
    for value in ["", "  \n", "[Inaudible]"] {
        #expect(throws: Gemini.Failure.empty) { try Dictation.combine(draft: "Previo", transcript: value) }
    }
}
