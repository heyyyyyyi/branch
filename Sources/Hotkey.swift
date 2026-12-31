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
        for (index,key) in [kVK_Space,kVK_LeftArrow,kVK_RightArrow,kVK_UpArrow,kVK_ANSI_B].enumerated() {
            var ref: EventHotKeyRef?
            let flags = index == 0 ? optionKey : optionKey|controlKey
            let result = RegisterEventHotKey(UInt32(key),UInt32(flags),EventHotKeyID(signature:sig,id:UInt32(index)),GetApplicationEventTarget(),0,&ref)
            if let ref = ref, result == noErr {handles.append(ref)}
            else {failed.append(["⌥Space","⌃⌥←","⌃⌥→","⌃⌥↑","⌃⌥B"][index])}
        }
        return failed
    }
    deinit { for ref in handles {UnregisterEventHotKey(ref)} }
}
