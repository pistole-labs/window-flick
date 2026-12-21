import AppKit
import Carbon

struct Shortcut: Codable, Equatable {
    let key: UInt32
    let modifiers: UInt32
    var valid: Bool {
        let allowed = UInt32(controlKey | optionKey | shiftKey | cmdKey)
        return key <= 127 && modifiers & ~allowed == 0 && modifiers & UInt32(controlKey | cmdKey) != 0
    }
    var label: String {
        var result = ""
        if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        let names: [UInt32: String] = [0:"A",1:"S",2:"D",3:"F",4:"H",5:"G",6:"Z",7:"X",8:"C",9:"V",11:"B",12:"Q",13:"W",14:"E",15:"R",16:"Y",17:"T",18:"1",19:"2",20:"3",21:"4",22:"6",23:"5",24:"=",25:"9",26:"7",27:"−",28:"8",29:"0",30:"]",31:"O",32:"U",33:"[",34:"I",35:"P",37:"L",38:"J",39:"'",40:"K",41:";",42:"\\",43:",",44:"/",45:"N",46:"M",47:".",36:"Return",48:"Tab",49:"Space",50:"`",51:"Delete",53:"Escape",123:"←",124:"→",125:"↓",126:"↑"]
        return result + (names[key] ?? "Key \(key)")
    }
    static func from(_ event: NSEvent) -> Shortcut {
        var modifiers: UInt32 = 0
        if event.modifierFlags.contains(.control) { modifiers |= UInt32(controlKey) }
        if event.modifierFlags.contains(.option) { modifiers |= UInt32(optionKey) }
        if event.modifierFlags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        if event.modifierFlags.contains(.command) { modifiers |= UInt32(cmdKey) }
        return Shortcut(key: UInt32(event.keyCode), modifiers: modifiers)
    }
}

struct ShortcutSettings: Codable {
    var bindings: [String: Shortcut]
    static var defaults: ShortcutSettings {
        let flags = UInt32(controlKey | optionKey)
        return ShortcutSettings(bindings: [
            Behavior.top.rawValue: Shortcut(key: 126, modifiers: flags),
            Behavior.bottom.rawValue: Shortcut(key: 125, modifiers: flags),
            Behavior.right.rawValue: Shortcut(key: 124, modifiers: flags),
            Behavior.left.rawValue: Shortcut(key: 123, modifiers: flags),
            Behavior.cycle.rawValue: Shortcut(key: 49, modifiers: flags)
        ])
    }
    static func migrated(_ old: ShortcutSettings) -> ShortcutSettings {
        // The old three actions have different meanings. Preserve only Cycle all's binding.
        var result = defaults
        result.bindings[Behavior.cycle.rawValue] = old.bindings[Behavior.cycle.rawValue].flatMap { $0.valid ? $0 : nil }
        if let cycle = result.bindings[Behavior.cycle.rawValue] {
            for action in [Behavior.top, .bottom, .right, .left] where result.bindings[action.rawValue] == cycle {
                result.bindings.removeValue(forKey: action.rawValue)
            }
        }
        return result
    }
    static func load() -> ShortcutSettings {
        if let data = UserDefaults.standard.data(forKey: "directionalShortcutsV1"),
           let value = try? JSONDecoder().decode(ShortcutSettings.self, from: data) {
            return ShortcutSettings(bindings: value.bindings.filter { Behavior(rawValue: $0.key) != nil && $0.value.valid })
        }
        if let data = UserDefaults.standard.data(forKey: "simpleShortcutsV1"),
           let old = try? JSONDecoder().decode(ShortcutSettings.self, from: data) {
            let result = migrated(old)
            result.save()
            return result
        }
        return .defaults
    }
    func save() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: "directionalShortcutsV1") }
    }

}

final class HotKeys {
    private var refs: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private var held = Set<UInt32>()
    private(set) var status: OSStatus = OSStatus(eventNotHandledErr)
    var fire: ((Behavior) -> Void)?
    init() {
        var types = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))
        ]
        status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context -> OSStatus in
            guard let event = event, let context = context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            let result = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, numericCast(MemoryLayout<EventHotKeyID>.size), nil, &id)
            guard result == noErr else { return result }
            guard id.signature == 0x53534854 else { return OSStatus(eventNotHandledErr) }
            let owner = Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue()
            if GetEventKind(event) == UInt32(kEventHotKeyReleased) { owner.held.remove(id.id); return noErr }
            guard owner.held.insert(id.id).inserted,
                  Behavior.allCases.indices.contains(Int(id.id)) else { return noErr }
            let behavior = Behavior.allCases[Int(id.id)]
            DispatchQueue.main.async { [weak owner] in owner?.fire?(behavior) }
            return noErr
        }, numericCast(types.count), &types, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }
    func clear() {
        for ref in refs { UnregisterEventHotKey(ref) }
        refs.removeAll(); held.removeAll()
    }
    // Return readable failures. Caller may restore the previous configuration.
    func install(_ settings: ShortcutSettings) -> [String] {
        clear()
        guard status == noErr else { return ["Keyboard handler could not start (\(status)). Restart the app."] }
        var failures: [String] = []
        var used: [Shortcut] = []
        for (index, behavior) in Behavior.allCases.enumerated() {
            guard let shortcut = settings.bindings[behavior.rawValue] else { continue }
            guard shortcut.valid, !used.contains(shortcut) else { failures.append("\(behavior.title): duplicate or invalid shortcut."); continue }
            used.append(shortcut)
            var ref: EventHotKeyRef?
            let result = RegisterEventHotKey(shortcut.key, shortcut.modifiers, EventHotKeyID(signature: 0x53534854, id: UInt32(index)), GetApplicationEventTarget(), 0, &ref)
            if result == noErr, let ref = ref { refs.append(ref) }
            else { failures.append("\(behavior.title): \(shortcut.label) is unavailable (\(result)). Choose another shortcut.") }
        }
        return failures
    }
    deinit { clear(); if let handler = handler { RemoveEventHandler(handler) } }
}
