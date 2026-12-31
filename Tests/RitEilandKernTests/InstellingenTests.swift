import Foundation
import RitEilandKern
import Testing

@Suite struct InstellingenTests {
    /// Een eigen plek per test, zodat de echte instellingen onaangeroerd blijven.
    private func metPlek(_ doe: (UserDefaults) throws -> Void) throws {
        let naam = "RitEilandTests.\(UUID().uuidString)"
        let plek = try #require(UserDefaults(suiteName: naam))
        defer { plek.removePersistentDomain(forName: naam) }
        try doe(plek)
    }

    @Test func beginwaardes() throws {
        try metPlek { plek in
            let begin = Instellingenopslag(plek).lees()
            #expect(begin.ftp == 195)
            #expect(begin.schakelstap == 5)
            #expect(begin.grenzen == Vermogensgrenzen(laagste: 40, hoogste: 600))
            #expect(begin.pauzeNa == 3)
            #expect(begin.rustwatt == 50)
            #expect(begin.terugIn == 10)
            #expect(begin.trainer == nil)
        }
    }

    @Test func blijvenBewaard() throws {
        try metPlek { plek in
            let trainer = GevondenApparaat(id: UUID(), naam: "KICKR CORE 1234")
            let nieuw = Instellingen(ftp: 210, schakelstap: 10, hoogsteDoel: 400, pauzeNa: 5, rustwatt: 60, terugIn: 0,
                trainer: trainer, hartslagmeter: GevondenApparaat(id: UUID(), naam: "Band 12"),
                shifters: [GevondenApparaat(id: UUID(), naam: "Zwift Click")])
            Instellingenopslag(plek).bewaar(nieuw)
            #expect(Instellingenopslag(plek).lees() == nieuw)
            Instellingenopslag(plek).bewaar(Instellingen())
            #expect(Instellingenopslag(plek).lees().trainer == nil)
            #expect(Instellingenopslag(plek).lees().hartslagmeter == nil)
            #expect(Instellingenopslag(plek).lees().shifters.isEmpty)
        }
    }

    @Test func waardesBlijvenBinnenHetBereik() {
        var instellingen = Instellingen(ftp: 0, schakelstap: 0, hoogsteDoel: 9999)
        #expect(instellingen == Instellingen(ftp: 50, schakelstap: 1, hoogsteDoel: 1000))
        instellingen.ftp = 5000
        instellingen.schakelstap = 99
        instellingen.hoogsteDoel = 1
        #expect(instellingen == Instellingen(ftp: 500, schakelstap: 50, hoogsteDoel: 100))
        #expect(instellingen.grenzen == Vermogensgrenzen(laagste: 40, hoogste: 100))
    }

    @Test func pauzewaardesBlijvenBinnenHetBereik() {
        var instellingen = Instellingen(pauzeNa: 0, rustwatt: 0, terugIn: -1)
        #expect(instellingen == Instellingen(pauzeNa: 2, rustwatt: 40, terugIn: 0))
        instellingen.pauzeNa = 999
        instellingen.rustwatt = 999
        instellingen.terugIn = 999
        #expect(instellingen == Instellingen(pauzeNa: 30, rustwatt: 100, terugIn: 60))
    }

    @Test func kapotteOpslagGeeftBruikbareWaardes() throws {
        try metPlek { plek in
            plek.set(Data("geen json".utf8), forKey: "instellingen")
            #expect(Instellingenopslag(plek).lees() == Instellingen())
            plek.set(
                Data(#"{"ftp": 220, "hoogsteDoel": 99999, "schakelstap": "vijf"}"#.utf8),
                forKey: "instellingen")
            #expect(
                Instellingenopslag(plek).lees() == Instellingen(ftp: 220, hoogsteDoel: 1000))
        }
    }
}
