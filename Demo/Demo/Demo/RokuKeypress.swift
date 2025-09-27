import Foundation

enum RokuKeypress: String {
    // Navigation
    case up = "Up"
    case down = "Down"
    case left = "Left"
    case right = "Right"
    case select = "Select"
    case back = "Back"
    case home = "Home"
    
    // Media controls
    case play = "Play"
    case pause = "Pause"
    case rev = "Rev"
    case fwd = "Fwd"
    
    // Volume controls
    case volumeUp = "VolumeUp"
    case volumeDown = "VolumeDown"
    case volumeMute = "VolumeMute"
    
    // Power
    case powerOff = "PowerOff"
    
    // Input
    case inputTuner = "InputTuner"
    case inputHDMI1 = "InputHDMI1"
    case inputHDMI2 = "InputHDMI2"
    case inputHDMI3 = "InputHDMI3"
    case inputHDMI4 = "InputHDMI4"
    
    // Text input
    case backspace = "Backspace"
} 