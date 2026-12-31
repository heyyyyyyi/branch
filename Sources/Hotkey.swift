import Carbon
import AppKit

private let sig: OSType = 0x42524e43
class Hotkeys {
    var handles = [EventHotKeyRef]()
    var onPress: (Int)->Void = {_ in}
    func install() -> [String] {
        var event = EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, e, p in
            var key = EventHotKeyID()
            guard let p = p, GetEventParameter(e,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&key)==noErr, key.signature == sig else {return OSStatus(eventNotHandledErr)}
            Unmanaged<Hotkeys>.fromOpaque(p).takeUnretainedValue().onPress(Int(key.id))
            return noErr
        },1,&event,Unmanaged.passUnretained(self).toOpaque(),nil)
        var failed = [String]()
        for (index,key) in [kVK_ANSI_B,kVK_LeftArrow,kVK_RightArrow,kVK_UpArrow].enumerated() {
            var ref: EventHotKeyRef?
            let flags = optionKey|controlKey
            let result = RegisterEventHotKey(UInt32(key),UInt32(flags),EventHotKeyID(signature:sig,id:UInt32(index)),GetApplicationEventTarget(),0,&ref)
            if let ref = ref, result == noErr {handles.append(ref)}
            else {failed.append(["⌃⌥B","⌃⌥←","⌃⌥→","⌃⌥↑"][index])}
        }
        return failed
    }
    deinit { for ref in handles {UnregisterEventHotKey(ref)} }
}
