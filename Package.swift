// swift-tools-version:5.10
import PackageDescription
// mac.sh verifies the pinned upstream archive and unpacks these two library targets.
let package = Package(name:"VibeKeyMobile",platforms:[.macOS("15.0")],
    targets:[
        .target(name:"ArgmaxCore",path:"build/argmax/Sources/ArgmaxCore"),
        .target(name:"WhisperKit",dependencies:["ArgmaxCore"],path:"build/argmax/Sources/WhisperKit"),
        .executableTarget(name:"VibeKeyMobile",dependencies:["WhisperKit"],path:"mac",exclude:["Resources"])])
