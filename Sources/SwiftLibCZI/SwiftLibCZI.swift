import CLibCZI
import Foundation
import CoreGraphics
import CoreImage

extension Array {
    init?<Subject>(mirrorChildValuesOf subject: Subject) {
        guard let array = Mirror(reflecting: subject).children.map(\.value) as? Self
                else { return nil }
        
        self = array
    }
}

extension Array where Element == Int32 {
    func asTuple() -> (Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32) {
        return (self.count>0 ? self[0] : 0,
                self.count>1 ? self[1] : 0,
                self.count>2 ? self[2] : 0,
                self.count>3 ? self[3] : 0,
                self.count>4 ? self[4] : 0,
                self.count>5 ? self[5] : 0,
                self.count>6 ? self[6] : 0,
                self.count>7 ? self[7] : 0,
                self.count>8 ? self[8] : 0)
    }
}

extension String {
    func cCharPointer() -> UnsafePointer<Int8> {
        let cString = self.utf8CString
        let pointer = UnsafeMutablePointer<Int8>.allocate(capacity: cString.count)
        cString.withUnsafeBufferPointer { cStringPointer in
            pointer.initialize(from: cStringPointer.baseAddress!, count: cString.count)
        }
        
        return UnsafePointer<Int8>(pointer)
    }
}

extension CGImage {
    func convertBgrToRgb() throws -> CGImage {
        let ciImage = CIImage(cgImage: self)
        
        let filter = CIFilter(name: "CIColorMatrix")
        filter?.setValue(ciImage, forKey: kCIInputImageKey)
        
        filter?.setValue(CIVector(x: 0, y: 0, z: 1, w: 0), forKey: "inputRVector")
        filter?.setValue(CIVector(x: 0, y: 1, z: 0, w: 0), forKey: "inputGVector")
        filter?.setValue(CIVector(x: 1, y: 0, z: 0, w: 0), forKey: "inputBVector")
        filter?.setValue(CIVector(x: 0, y: 0, z: 0, w: 1), forKey: "inputAVector")
        
        guard let outputImage = filter?.outputImage else {
            throw LibCZIError.internalError
        }
        
        let context = CIContext()
        guard let rgbCGImage = context.createCGImage(outputImage, from: outputImage.extent) else {
            throw LibCZIError.internalError
        }
        
        return rgbCGImage
    }
}

public struct LibCZIBuildInfo {
    let compilerIdentification: String?
    let repositoryUrl: String?
    let repositoryBranch: String?
    let repositoryTag: String?
}

public enum PixelType : Int, Sendable {
    case Gray8 = 0
    case Gray16 = 1
    case Gray32Float = 2
    case Bgr24 = 3
    case Bgr48 = 4
    case Bgr96Float = 8
    case Bgra32 = 9
    case Gray64ComplexFloat = 10
    case Bgr192ComplexFloat = 11
    case Gray32 = 12
    case Gray64Float = 13
    case Invalid = 0xff
    
    func bytesPerPixel() -> Int {
        switch self {
        case .Gray8:
            1
        case .Gray16:
            2
        case .Bgr24:
            3
        case .Bgra32, .Gray32:
            4
        case .Bgr48:
            6
        case .Gray64Float, .Gray64ComplexFloat:
            8
        case .Bgr96Float:
            12
        case .Bgr192ComplexFloat:
            24
        default:
            0
        }
    }
    
    func bitsPerComponent() -> Int {
        switch self {
        case .Gray8, .Bgr24, .Bgra32:
            8
        case .Gray16, .Bgr48:
            16
        case .Gray32, .Gray32Float, .Bgr96Float:
            32
        case .Gray64Float, .Gray64ComplexFloat, .Bgr192ComplexFloat:
            64
        case .Invalid:
            0
        }
    }
    
    func isGray() -> Bool {
        switch self {
        case .Gray8, .Gray16, .Gray32, .Gray32Float, .Gray64Float, .Gray64ComplexFloat:
            true
        default:
            false
        }
    }
    
    func isBgrFormat() -> Bool {
        switch self {
        case .Bgr24, .Bgr48, .Bgr96Float, .Bgra32, .Bgr192ComplexFloat:
            true
        default:
            false
        }
    }
    
    func isBgraFormat() -> Bool {
        switch self {
        case .Bgra32:
            true
        default:
            false
        }
    }
    
    func needs16BitLut() -> Bool {
        switch self {
        case .Gray16, .Bgr48:
            true
        default:
            false
        }
    }
}

public struct Coordinate: Sendable {
    public var coords: Dictionary<Dimension, Int> = [:]
    
    public init() { }
    
    public init(_ coords: Dictionary<Dimension, Int>) {
        self.coords = coords
    }
    
    func toInterop() -> CoordinateInterop {
        var result = CoordinateInterop()
        let sorted = coords.sorted(by: { $0.0.rawValue < $1.0.rawValue })
        var coordArray = Array<Int32>(repeating: 0, count: 9)
        var dims = DimOptions()
        var index = 0
        
        for dim in sorted {
            dims.insert(dim.0.dimOption)
            coordArray[index] = Int32(dim.1)
            index += 1
        }
        
        result.dimensions_valid=dims.rawValue
        result.value = coordArray.asTuple()
        
        return result
    }
}

public enum LibCZIError : Error {
    case generalError
    case notOpened
    case invalidArgument
    case outOfMemory
    case internalError
    case indexOutOfRange
}

func checkLibCZIErrorCode(_ code: LibCZIApiErrorCode) throws {
    if(code == LibCZIApi_ErrorCode_OK) {
        return
    }
    
    switch code {
    case LibCZIApi_ErrorCode_InvalidArgument:
        throw LibCZIError.invalidArgument
    case LibCZIApi_ErrorCode_OutOfMemory:
        throw LibCZIError.outOfMemory
    case LibCZIApi_ErrorCode_InvalidHandle:
        throw LibCZIError.internalError
    case LibCZIApi_ErrorCode_UnspecifiedError:
        throw LibCZIError.generalError
    case LibCZIApi_ErrorCode_IndexOutOfRange:
        throw LibCZIError.indexOutOfRange
    case LibCZIApi_ErrorCode_LockUnlockSemanticViolated:
        throw LibCZIError.internalError
    default:
        throw LibCZIError.generalError
    }
}

public func LibCZIGetBuildInfo() -> LibCZIBuildInfo {
    var interopInfo = LibCZIBuildInformationInterop()
    libCZI_GetLibCZIBuildInformation(&interopInfo)
    let compilerIdentification = String(validatingCString: interopInfo.compilerIdentification)
    let repositoryTag = String(validatingCString: interopInfo.repositoryTag)
    let repositoryBranch = String(validatingCString: interopInfo.repositoryBranch)
    let repositoryUrl = String(validatingCString: interopInfo.repositoryUrl)
    
    libCZI_Free(interopInfo.compilerIdentification)
    libCZI_Free(interopInfo.repositoryBranch)
    libCZI_Free(interopInfo.repositoryTag)
    libCZI_Free(interopInfo.repositoryUrl)
    
    return LibCZIBuildInfo(compilerIdentification: compilerIdentification, repositoryUrl: repositoryUrl, repositoryBranch: repositoryBranch, repositoryTag: repositoryTag)
}

public struct LibCZIVersionInfo
{
    /// the major version number.
    let major: Int32;
    /// The minor version number.
    let minor: Int32;
    /// The patch version number.
    let patch: Int32;
    /// The tweak version number.
    let tweak: Int32;
};

public struct Rect: Sendable {
    public let x, y, w, h: Int
    
    internal func toInterop() -> IntRectInterop {
        IntRectInterop(x: Int32(x), y: Int32(y), w: Int32(w), h: Int32(h))
    }
    
    public init(x: Int, y: Int, w: Int, h: Int) {
        self.x = x
        self.y = y
        self.w = w
        self.h = h
    }
    
    internal init (_ from: IntRectInterop) {
        x = Int(from.x)
        y = Int(from.y)
        w = Int(from.w)
        h = Int(from.h)
    }
}

public struct Statistics: Sendable {
    public let subBlockCount: Int
    public let mIndices: Range<Int>
    public let boundingBox: Rect
    public let dimBounds: [DimensionBounds]
    public let boundsPerScene: [Int : Rect]
    public let pixelType: PixelType
}

public struct PixelDataInfo {
    let width, height: Int
    let stride: Int
    let pixelType: PixelType
}

public enum Dimension : Int, Sendable {
    case Z = 1, C = 2, T = 3, R = 4, S = 5, I = 6, H = 7, V = 8, B = 9
    
    var dimOption : DimOptions {
        get {
            switch self {
            case .Z:
                    .Z
            case .C:
                    .C
            case .T:
                    .T
            case .R:
                    .R
            case .S:
                    .S
            case .I:
                    .I
            case .H:
                    .H
            case .V:
                    .V
            case .B:
                    .B
            }
        }
    }
}

struct DimOptions: OptionSet {
    let rawValue: UInt32
    
    static let Z = DimOptions(rawValue: 1 << 0)
    static let C = DimOptions(rawValue: 1 << 1)
    static let T = DimOptions(rawValue: 1 << 2)
    static let R = DimOptions(rawValue: 1 << 3)
    static let S = DimOptions(rawValue: 1 << 4)
    static let I = DimOptions(rawValue: 1 << 5)
    static let H = DimOptions(rawValue: 1 << 6)
    static let V = DimOptions(rawValue: 1 << 7)
    static let B = DimOptions(rawValue: 1 << 8)
}

public struct DimensionBounds: Sendable {
    public let dimension : Dimension
    public let bounds: Range<Int>
}

public extension Array where Element == DimensionBounds {
    func boundsFor(_ dim: Dimension) -> Range<Int>? {
        self.first{ $0.dimension == dim }?.bounds
    }
}

func dimensionBoundsFromInterop(interop: DimBoundsInterop) -> [DimensionBounds]{
    var result = [DimensionBounds]()
    var index = 0
    
    let dimOptions = DimOptions(rawValue: interop.dimensions_valid)
    let start = Array<Int32>.init(mirrorChildValuesOf: interop.start)!
    let size = Array<Int32>.init(mirrorChildValuesOf: interop.size)!
    
    if(dimOptions.contains(.Z)) {
        let bounds = DimensionBounds(dimension: .Z, bounds: Int(start[index])..<Int(start[index])+Int(size[index]))
        result.append(bounds)
        index += 1
    }
    if(dimOptions.contains(.C)) {
        let bounds = DimensionBounds(dimension: .C, bounds: Int(start[index])..<Int(start[index])+Int(size[index]))
        result.append(bounds)
        index += 1
    }
    if(dimOptions.contains(.T)) {
        let bounds = DimensionBounds(dimension: .T, bounds: Int(start[index])..<Int(start[index])+Int(size[index]))
        result.append(bounds)
        index += 1
    }
    if(dimOptions.contains(.R)) {
        let bounds = DimensionBounds(dimension: .R, bounds: Int(start[index])..<Int(start[index])+Int(size[index]))
        result.append(bounds)
        index += 1
    }
    if(dimOptions.contains(.S)) {
        let bounds = DimensionBounds(dimension: .S, bounds: Int(start[index])..<Int(start[index])+Int(size[index]))
        result.append(bounds)
        index += 1
    }
    if(dimOptions.contains(.I)) {
        let bounds = DimensionBounds(dimension: .I, bounds: Int(start[index])..<Int(start[index])+Int(size[index]))
        result.append(bounds)
        index += 1
    }
    if(dimOptions.contains(.H)) {
        let bounds = DimensionBounds(dimension: .H, bounds: Int(start[index])..<Int(start[index])+Int(size[index]))
        result.append(bounds)
        index += 1
    }
    if(dimOptions.contains(.V)) {
        let bounds = DimensionBounds(dimension: .V, bounds: Int(start[index])..<Int(start[index])+Int(size[index]))
        result.append(bounds)
        index += 1
    }
    if(dimOptions.contains(.B)) {
        let bounds = DimensionBounds(dimension: .B, bounds: Int(start[index])..<Int(start[index])+Int(size[index]))
        result.append(bounds)
        index += 1
    }
    
    return result
}

public func LibCZIGetVersionInfo() -> LibCZIVersionInfo {
    var interopInfo = LibCZIVersionInfoInterop()
    libCZI_GetLibCZIVersionInfo(&interopInfo)
    
    return LibCZIVersionInfo(major: interopInfo.major, minor: interopInfo.minor, patch: interopInfo.patch, tweak: interopInfo.tweak)
}

public class CZIReader {
    private let internalReader: CziReaderObjectHandle
    private var internalPath: String?
    private var internalFilename: String?
    private var internalOpen = false
    private var internalStatistics: Statistics?
    private var internalDisplaySettings: DisplaySettingsHandle?
    
    var path : String? {
        get {return internalPath}
    }
    
    var filename : String? {
        get {return internalFilename}
    }
    
    var isOpen : Bool {
        get {internalOpen}
    }
    
    public init() {
        var handle = CziReaderObjectHandle()
        libCZI_CreateReader(&handle)
        internalReader = handle
    }
    
    public func open(_ path: String) throws {
        var handle = InputStreamObjectHandle()
        try checkLibCZIErrorCode(path.withCString { cString in
            libCZI_CreateInputStreamFromFileUTF8(cString, &handle)
        })
        
        var readerOpenInfo = ReaderOpenInfoInterop(streamObject: handle)
        
        try checkLibCZIErrorCode(libCZI_ReaderOpen(internalReader, &readerOpenInfo))
        internalOpen = true
        internalFilename = URL(filePath: path).lastPathComponent
        internalPath = path
        
        internalStatistics = try loadStatistics()
        internalDisplaySettings = try getDisplaySettings()
    }
    
    public func getImageBytes<E, Result>(coordinates: Coordinate, roi: Rect, scale: Double = 1.0,_ body: (_ info: PixelDataInfo, _ data: RawSpan) throws(E) -> Result) throws -> Result where E : Error, Result : ~Copyable {
        if(internalOpen == false) {
            throw LibCZIError.notOpened
        }
        
        var internalAccessor = SingleChannelScalingTileAccessorObjectHandle()
        try checkLibCZIErrorCode(libCZI_CreateSingleChannelTileAccessor(internalReader, &internalAccessor))
        
        var coordinate = coordinates.toInterop()
        var options = AccessorOptionsInterop()
        var bitmap = BitmapObjectHandle()
        var interopRoi = roi.toInterop()
        
        try checkLibCZIErrorCode(libCZI_SingleChannelTileAccessorGet(internalAccessor, &coordinate, &interopRoi, Float(scale), &options, &bitmap))
        
        var info = BitmapInfoInterop()
        try checkLibCZIErrorCode(libCZI_BitmapGetInfo(bitmap, &info))
        
        var lockInfo = BitmapLockInfoInterop()
        try checkLibCZIErrorCode(libCZI_BitmapLock(bitmap, &lockInfo))
        
        let pixelType = PixelType(rawValue: Int(info.pixelType))
        guard let pixelType else { throw LibCZIError.internalError }
        let buffer = RawSpan(_unsafeStart: lockInfo.ptrDataRoi.assumingMemoryBound(to: UInt8.self), count: Int(lockInfo.size))
        
        let pixelInfo = PixelDataInfo(width: Int(info.width), height: Int(info.height), stride: Int(lockInfo.stride), pixelType: pixelType)
        
        let result = try body(pixelInfo, buffer)
        
        try checkLibCZIErrorCode(libCZI_BitmapUnlock(bitmap))
        try checkLibCZIErrorCode(libCZI_ReleaseBitmap(bitmap))
        
        return result
    }
    
    public func getImage(coordinates: Coordinate, roi: Rect, scale: Double = 1.0) throws -> CGImage {
        return try self.getImageBytes(coordinates: coordinates, roi: roi, scale: scale) {info, span in
            try cgImageFromRawSpan(info: info, data: span)
        }
    }
    
    public func getCompositeImage(coordinates: Coordinate, roi: Rect, scale: Double = 1.0) throws -> CGImage {
        return try self.getCompositeImageBytes(coordinates: coordinates, roi: roi, scale: scale) {info, span in
            try cgImageFromRawSpan(info: info, data: span)
        }
    }
    
    public func getCompositeImageBytes<E, Result>(coordinates: Coordinate, roi: Rect, scale: Double = 1.0, _ body: (_ info: PixelDataInfo, _ data: RawSpan) throws(E) -> Result) throws -> Result where E : Error, Result : ~Copyable {
        if(internalOpen == false) {
            throw LibCZIError.notOpened
        }
        
        if(coordinates.coords.keys.contains(.C)) {
            throw LibCZIError.invalidArgument
        }
        
        guard let displaySettings = internalDisplaySettings, let statistics = internalStatistics else { throw LibCZIError.internalError }
        
        guard let channelBounds = statistics.dimBounds.first(where: {bounds in bounds.dimension == .C})?.bounds else { throw LibCZIError.indexOutOfRange }
        
        var internalAccessor = SingleChannelScalingTileAccessorObjectHandle()
        try checkLibCZIErrorCode(libCZI_CreateSingleChannelTileAccessor(internalReader, &internalAccessor))
        
        var options = AccessorOptionsInterop()
        options.use_visibility_check_optimization = true
        options.additional_parameters = "{'mask_aware':true}".cCharPointer()
        var interopRoi = roi.toInterop()
        
        var bitmaps: [BitmapObjectHandle] = []
        var channelInfos: [CompositionChannelInfoInterop] = []
        
        for channelIndex in channelBounds {
            var bitmapHandle = BitmapObjectHandle()
            
            var coordWithChannel = coordinates
            coordWithChannel.coords[.C] = channelIndex
            var coordInterop = coordWithChannel.toInterop()
            
            try checkLibCZIErrorCode(libCZI_SingleChannelTileAccessorGet(internalAccessor, &coordInterop, &interopRoi, Float(scale), &options, &bitmapHandle))
            bitmaps.append(bitmapHandle)
            
            var bitmapInfo = BitmapInfoInterop()
            libCZI_BitmapGetInfo(bitmapHandle, &bitmapInfo)
            guard let pixelType = PixelType(rawValue: Int(bitmapInfo.pixelType)) else { throw LibCZIError.internalError }
            
            var channelCompositionInfo = CompositionChannelInfoInterop()
            try checkLibCZIErrorCode(libCZI_CompositorFillOutCompositionChannelInfoInterop(displaySettings, Int32(channelIndex), pixelType.needs16BitLut(), &channelCompositionInfo))
            channelInfos.append(channelCompositionInfo)
        }
        
        var finalBitmap = BitmapObjectHandle()
        
        try checkLibCZIErrorCode(libCZI_CompositorDoMultiChannelComposition(Int32(bitmaps.count), &bitmaps, &channelInfos, &finalBitmap))
        
        for bitmap in bitmaps {
            try checkLibCZIErrorCode(libCZI_ReleaseBitmap(bitmap))
        }
        
        for channelInfo in channelInfos {
            if channelInfo.look_up_table_element_count != 0 {
                libCZI_Free(UnsafeMutableRawPointer(mutating: channelInfo.ptr_look_up_table))
            }
        }
        
        var info = BitmapInfoInterop()
        try checkLibCZIErrorCode(libCZI_BitmapGetInfo(finalBitmap, &info))
        
        var lockInfo = BitmapLockInfoInterop()
        try checkLibCZIErrorCode(libCZI_BitmapLock(finalBitmap, &lockInfo))
        
        let pixelType = PixelType(rawValue: Int(info.pixelType))
        guard let pixelType else { throw LibCZIError.internalError }
        let buffer = RawSpan(_unsafeStart: lockInfo.ptrDataRoi.assumingMemoryBound(to: UInt8.self), count: Int(lockInfo.size))
        
        let pixelInfo = PixelDataInfo(width: Int(info.width), height: Int(info.height), stride: Int(lockInfo.stride), pixelType: pixelType)
        
        let result = try body(pixelInfo, buffer)
        
        try checkLibCZIErrorCode(libCZI_BitmapUnlock(finalBitmap))
        try checkLibCZIErrorCode(libCZI_ReleaseBitmap(finalBitmap))
        
        return result
    }
    
    func cgImageFromRawSpan(info: PixelDataInfo, data: RawSpan) throws -> CGImage {
        try data.withUnsafeBytes { bytes in
            let bmpData = CFDataCreate(kCFAllocatorDefault, bytes.baseAddress, CFIndex(bytes.count))
            guard let bmpData else { throw LibCZIError.internalError }
            
            let dataProvider = CGDataProvider(data: bmpData)
            guard let dataProvider else { throw LibCZIError.internalError }
            
            var space: CGColorSpace?
            if info.pixelType.isGray() {
                space = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)
            } else {
                space = CGColorSpace(name: CGColorSpace.sRGB)
            }
            
            guard let space else { throw LibCZIError.internalError }
            
            let bitmapInfo = CGBitmapInfo(alpha: info.pixelType.isBgraFormat() ? CGImageAlphaInfo.last : CGImageAlphaInfo.none)
            let result = CGImage(width: Int(info.width),
                                 height: Int(info.height),
                                 bitsPerComponent: info.pixelType.bitsPerComponent(),
                                 bitsPerPixel: 8 * info.pixelType.bytesPerPixel(),
                                 bytesPerRow: Int(info.stride),
                                 space: space,
                                 bitmapInfo: bitmapInfo,
                                 provider: dataProvider,
                                 decode: nil,
                                 shouldInterpolate: false,
                                 intent: .defaultIntent)
            
            guard var result else { throw LibCZIError.internalError }
            
            if info.pixelType.isBgrFormat() {
                result = try result.convertBgrToRgb()
            }
            
            return result
        }
    }
    
    public func loadStatistics() throws -> Statistics {
        if(internalOpen == false) {
            throw LibCZIError.notOpened
        }
        
        var interopStatistics = SubBlockStatisticsInteropEx()
        var sceneCount : Int32 = 0;
        try checkLibCZIErrorCode(libCZI_ReaderGetStatisticsEx(internalReader, &interopStatistics, &sceneCount))
        if(interopStatistics.max_m_index == Int32.max || interopStatistics.max_m_index == Int32.min ) {
            interopStatistics.max_m_index = 0
            interopStatistics.min_m_index = 0
        }
        
        let interopPointer = UnsafeMutablePointer<UInt8>.allocate(capacity: MemoryLayout<SubBlockStatisticsInteropEx>.size + (MemoryLayout<BoundingBoxesInterop>.size * Int(sceneCount)))
        try interopPointer.withMemoryRebound(to: SubBlockStatisticsInteropEx.self, capacity: 1, { pointer in
            try checkLibCZIErrorCode(libCZI_ReaderGetStatisticsEx(internalReader, pointer, &sceneCount))
        })
        
        let arrayPointer = interopPointer.advanced(by: MemoryLayout<SubBlockStatisticsInteropEx>.size)
        var boundsPerScene = [Int : Rect]()
        
        
        arrayPointer.withMemoryRebound(to: BoundingBoxesInterop.self, capacity: Int(sceneCount)) { pointer in
            let buffer = UnsafeMutableBufferPointer(start: pointer, count: Int(sceneCount))
            let array  = Array(buffer)
            
            for bbox in array {
                boundsPerScene[Int(bbox.sceneIndex)] = Rect(bbox.bounding_box)
            }
        }
        
        if boundsPerScene.isEmpty {
            boundsPerScene[0] = Rect(interopStatistics.bounding_box)
        }
        
        var internalSubBlock = SubBlockObjectHandle()
        try checkLibCZIErrorCode(libCZI_ReaderReadSubBlock(internalReader, 0, &internalSubBlock))
        var internalBlockInfo = SubBlockInfoInterop()
        try checkLibCZIErrorCode(libCZI_SubBlockGetInfo(internalSubBlock, &internalBlockInfo))
        
        interopPointer.deallocate()
        
        return Statistics(
            subBlockCount: Int(interopStatistics.sub_block_count),
            mIndices: Int(interopStatistics.min_m_index)..<Int(interopStatistics.max_m_index),
            boundingBox: Rect(interopStatistics.bounding_box),
            dimBounds: dimensionBoundsFromInterop(interop: interopStatistics.dim_bounds),
            boundsPerScene: boundsPerScene,
            pixelType: PixelType(rawValue: Int(internalBlockInfo.pixel_type))!
        )
    }
    
    func getDisplaySettings() throws -> DisplaySettingsHandle {
        if(internalOpen == false) {
            throw LibCZIError.notOpened
        }
        
        var internalSegment = MetadataSegmentObjectHandle()
        try checkLibCZIErrorCode(libCZI_ReaderGetMetadataSegment(internalReader, &internalSegment))
        
        var internalDocInfo = CziDocumentInfoHandle()
        try checkLibCZIErrorCode(libCZI_MetadataSegmentGetCziDocumentInfo(internalSegment, &internalDocInfo))
        
        var internalDisplaySettings = DisplaySettingsHandle()
        try checkLibCZIErrorCode(libCZI_CziDocumentInfoGetDisplaySettings(internalDocInfo, &internalDisplaySettings))
        
        return internalDisplaySettings
    }
    
    deinit {
        libCZI_ReleaseReader(internalReader)
    }
}
