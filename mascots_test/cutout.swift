import Foundation
import Vision
import AppKit
import CoreImage

// usage: cutout <input> <output>
let args = CommandLine.arguments
guard args.count >= 3,
      let src = NSImage(contentsOfFile: args[1]),
      let cg = src.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    print("bad input"); exit(1)
}

let req = VNGenerateForegroundInstanceMaskRequest()
let handler = VNImageRequestHandler(cgImage: cg, options: [:])
try handler.perform([req])

guard let result = req.results?.first else { print("no subject"); exit(2) }

let masked = try result.generateMaskedImage(
    ofInstances: result.allInstances,
    from: handler,
    croppedToInstancesExtent: false
)
let ci = CIImage(cvPixelBuffer: masked)
let ctx = CIContext()
guard let outCG = ctx.createCGImage(ci, from: ci.extent) else { print("render failed"); exit(3) }

let rep = NSBitmapImageRep(cgImage: outCG)
rep.size = NSSize(width: outCG.width, height: outCG.height)
guard let data = rep.representation(using: .png, properties: [:]) else { print("png failed"); exit(4) }
try data.write(to: URL(fileURLWithPath: args[2]))
print("ok \(outCG.width)x\(outCG.height)")
