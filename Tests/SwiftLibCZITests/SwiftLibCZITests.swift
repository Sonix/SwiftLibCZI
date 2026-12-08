import Testing
import CoreImage
import Foundation
@testable import SwiftLibCZI


func pathForFile(_ path: String, _ ext: String) -> String {
    return Bundle.module.path(forResource: path, ofType: ext) ?? ""
}

func cziFile(_ name: String) -> String {
    pathForFile(name, "czi")
}

extension String {
    func splitNameAndExtension() -> (String, String) {
        ((self as NSString).deletingPathExtension, (self as NSString).pathExtension)
    }
}


struct Testdata {
    let name: String
    var path: String {
        let (name, ext) = name.splitNameAndExtension()
        return pathForFile(name, ext)
    }
    
    init(_ name: String) {
        self.name = name
    }
    
    static let RGBcube = Testdata("rgbcube.czi")
    
    static var All : [Testdata] { [RGBcube] }
}

@Test func testBuildInfo() async throws {
    let info = LibCZIGetBuildInfo()
    #expect(info.compilerIdentification != nil)
    #expect(info.compilerIdentification!.contains("Clang"))
}

@Test func testVersionInfo() async throws {
    let info = LibCZIGetVersionInfo()
    #expect(info.major == 0)
    #expect(info.minor > 0)
}

@Test(arguments: Testdata.All)
func testOpen(_ file: Testdata) async throws {
    let reader = CZIReader()
    try reader.open(file.path)
}

@Test(arguments: Testdata.All)
func testStatistics(_ file: Testdata) async throws {
    let reader = CZIReader()
    try reader.open(file.path)
    let statistics = try reader.loadStatistics()
    #expect(statistics.subBlockCount > 0)
    #expect(statistics.boundingBox.w > 1)
    #expect(!statistics.dimBounds.isEmpty)
}

@Test(arguments: Testdata.All)
func testGetSingleChannel(_ file: Testdata) async throws {
    let reader = CZIReader()
    try reader.open(file.path)
    let statistics = try reader.loadStatistics()
    
    var dimCoords = Coordinate()
    
    for dimbounds in statistics.dimBounds {
        if dimbounds.dimension == .S {
            continue
        }
        
        var position = 0
        
        switch dimbounds.dimension {
        case .S:
            continue
        case .Z:
            if dimbounds.bounds.count > 1 {
                position = dimbounds.bounds.lowerBound + (dimbounds.bounds.upperBound-dimbounds.bounds.lowerBound) / 2
            }
        default:
            break
        }
        
        dimCoords.coords[dimbounds.dimension] = position
    }
    
    
    
    let result = try reader.getImage(coordinates: dimCoords, roi: statistics.boundsPerScene[0]!)
    #expect(result.width > 0)
    #expect(result.height > 0)
}

@Test(arguments: Testdata.All)
func testGetSingleChannelScaledTo512(_ file: Testdata) async throws {
    let reader = CZIReader()
    try reader.open(file.path)
    let statistics = try reader.loadStatistics()
    
    var dimCoords = Coordinate()
    
    for dimbounds in statistics.dimBounds {
        if dimbounds.dimension == .S {
            continue
        }
        
        var position = 0
        
        switch dimbounds.dimension {
        case .S:
            continue
        case .Z:
            if dimbounds.bounds.count > 1 {
                position = dimbounds.bounds.lowerBound + (dimbounds.bounds.upperBound-dimbounds.bounds.lowerBound) / 2
            }
        default:
            break
        }
        
        dimCoords.coords[dimbounds.dimension] = position
    }
    
    
    let bounds =  statistics.boundsPerScene[0]!
    let longestExtend = bounds.w > bounds.h ? bounds.w : bounds.h
    var scale = Double(512) / Double(longestExtend)
    var scaleUp = 1.0
    if scale > 1.0 {
        scaleUp = scale
        scale = 1.0
    }
    
    let result = try reader.getImage(coordinates: dimCoords, roi: bounds, scale: scale)
    var ciImage = CIImage(cgImage: result)
    let ciContext = CIContext()
    if(scaleUp > 1.0) {
        ciImage = ciImage.transformed(by: CGAffineTransform(scaleX: scaleUp, y: scaleUp))
    }
    
    #expect(ciImage.extent.width <= 512)
    #expect(ciImage.extent.height <= 512)
}

@Test(arguments: Testdata.All)
func testGetComposite(_ file: Testdata) async throws {
    let reader = CZIReader()
    try reader.open(file.path)
    let statistics = try reader.loadStatistics()
    
    var dimCoords = Coordinate()
    
    for dimbounds in statistics.dimBounds {
        if dimbounds.dimension == .S || dimbounds.dimension == .C {
            continue
        }
        
        var position = 0
        
        switch dimbounds.dimension {
        case .S:
            fallthrough
        case .C:
            continue
        case .Z:
            if dimbounds.bounds.count > 1 {
                position = dimbounds.bounds.lowerBound + (dimbounds.bounds.upperBound-dimbounds.bounds.lowerBound) / 2
            }
        default:
            break
        }
        
        dimCoords.coords[dimbounds.dimension] = position
    }
    
    
    
    let result = try reader.getCompositeImage(coordinates: dimCoords, roi: statistics.boundsPerScene[0]!)
    let ciImage = CIImage(cgImage: result)
    let ciContext = CIContext()
        
    #expect(result.width > 0)
    #expect(result.height > 0)
}
