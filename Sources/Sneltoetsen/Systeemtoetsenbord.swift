import Carbon.HIToolbox

/// De sneltoetsen van macOS zelf. Dit is de enige plek met Carbon.
///
/// macOS geeft alleen de vastgelegde toetsen door. De app leest niet mee met
/// wat er verder wordt getypt en heeft daarom geen toegankelijkheidsrechten nodig.
@MainActor
public final class Systeemtoetsenbord: Toetsenbord {
    private struct Vastgelegd {
        let verwijzing: EventHotKeyRef
        let actie: @MainActor () -> Void
    }

    /// Herkent de eigen toetsen: "RitE".
    static let kenmerk: OSType = 0x5269_7445

    private var vastgelegd: [UInt32: Vastgelegd] = [:]
    private var luisteraar: EventHandlerRef?
    /// Telt door, zodat een laat bericht nooit bij een nieuwe toets hoort.
    private(set) var laatsteNummer: UInt32 = 0

    public init() {}

    isolated deinit { geefVrij() }

    public func legVast(_ acties: [Sneltoets: @MainActor () -> Void]) -> Set<Sneltoets> {
        geefVrij()
        guard luister() else { return Set(acties.keys) }
        var bezet: Set<Sneltoets> = []
        for (toets, actie) in acties {
            laatsteNummer += 1
            var verwijzing: EventHotKeyRef?
            // Exclusief: alleen dan meldt macOS dat een toets al bezet is.
            let uitslag = RegisterEventHotKey(
                toets.toetscode, toets.hulptoetsen,
                EventHotKeyID(signature: Self.kenmerk, id: laatsteNummer),
                GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &verwijzing)
            if uitslag == noErr, let verwijzing {
                vastgelegd[laatsteNummer] = Vastgelegd(verwijzing: verwijzing, actie: actie)
            } else {
                bezet.insert(toets)
            }
        }
        return bezet
    }

    public func geefVrij() {
        for toets in vastgelegd.values { UnregisterEventHotKey(toets.verwijzing) }
        vastgelegd = [:]
        if let luisteraar { RemoveEventHandler(luisteraar) }
        luisteraar = nil
    }

    private func luister() -> Bool {
        var soort = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // Ongeteld verwijzen mag: `geefVrij` haalt de luisteraar weg voordat dit object verdwijnt.
        return InstallEventHandler(
            GetApplicationEventTarget(),
            { _, bericht, eigenaar in
                guard let bericht, let eigenaar else { return OSStatus(eventNotHandledErr) }
                var toets = EventHotKeyID()
                let uitslag = GetEventParameter(
                    bericht, EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil,
                    &toets)
                guard uitslag == noErr, toets.signature == Systeemtoetsenbord.kenmerk else {
                    return OSStatus(eventNotHandledErr)
                }
                let nummer = toets.id
                nonisolated(unsafe) let plek = eigenaar
                // macOS levert deze berichten altijd op de hoofdthread af.
                return MainActor.assumeIsolated {
                    let toetsenbord = Unmanaged<Systeemtoetsenbord>.fromOpaque(plek)
                        .takeUnretainedValue()
                    guard let actie = toetsenbord.vastgelegd[nummer]?.actie else {
                        return OSStatus(eventNotHandledErr)
                    }
                    actie()
                    return noErr
                }
            },
            1, &soort, Unmanaged.passUnretained(self).toOpaque(), &luisteraar) == noErr
    }
}
