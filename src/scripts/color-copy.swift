#!/usr/bin/env swift

import AppKit
import ScreenCaptureKit
import CoreMedia
import CoreVideo

final class FrameGrabber: NSObject, SCStreamOutput {
    var onFrame: ((CMSampleBuffer) -> Void)?

    func stream(_ stream: SCStream,
                didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
                of type: SCStreamOutputType) {
        onFrame?(sampleBuffer)
    }
}

// Strong references
var stream: SCStream?
var grabber: FrameGrabber?

let queue = DispatchQueue(label: "pixel.grabber.queue")

func clamp(_ value: CGFloat, min: CGFloat, max: CGFloat) -> CGFloat {
    Swift.max(min, Swift.min(value, max))
}

Task {
    do {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first else {
            print("No display found")
            exit(1)
        }

        guard let screen = NSScreen.main else {
            print("No NSScreen")
            exit(1)
        }

        let scale = screen.backingScaleFactor
        let screenFrame = screen.frame

        let mouse = NSEvent.mouseLocation

        // Convert to screen-local coordinates
        let localX = mouse.x - screenFrame.origin.x
        let localY = (screenFrame.height - mouse.y) - screenFrame.origin.y

        // Convert to pixel coordinates
        var px = localX * scale
        var py = localY * scale

        // Clamp to display bounds
        px = clamp(px, min: 0, max: CGFloat(display.width - 1))
        py = clamp(py, min: 0, max: CGFloat(display.height - 1))

        let rect = CGRect(x: px, y: py, width: 1, height: 1)

        let filter = SCContentFilter(display: display, excludingWindows: [])

        let config = SCStreamConfiguration()
        config.sourceRect = rect
        config.width = 1
        config.height = 1
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        config.showsCursor = false

        grabber = FrameGrabber()
        stream = SCStream(filter: filter, configuration: config, delegate: nil)

        grabber?.onFrame = { sampleBuffer in
            guard let stream = stream else { return }

            stream.stopCapture()

            guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
                exit(1)
            }

            CVPixelBufferLockBaseAddress(buffer, .readOnly)
            let base = CVPixelBufferGetBaseAddress(buffer)!
                .assumingMemoryBound(to: UInt8.self)

            let b = base[0]
            let g = base[1]
            let r = base[2]

            CVPixelBufferUnlockBaseAddress(buffer, .readOnly)

            let hex = String(format: "#%02X%02X%02X", r, g, b)

            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(hex, forType: .string)

            print("Copied color:", hex)
            exit(0)
        }

        try stream?.addStreamOutput(
            grabber!,
            type: .screen,
            sampleHandlerQueue: queue
        )

        try await stream?.startCapture()

    } catch {
        print("Error:", error)
        exit(1)
    }
}

RunLoop.main.run()
