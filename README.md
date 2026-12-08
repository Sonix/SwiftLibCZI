# SwiftLibCZI
_SwiftLibCZI_ is a Swift wrapper around [libCZI](https://github.com/ZEISS/libczi). Currently, its functionality is limited to obtaining (optionally scaled) Images of single channels or a composite of all channels in a CZI. 

## Usage
A basic example of using SwiftLibCZI to read a multi-channel composite:

```swift
let reader = CZIReader()
// rgbcube.czi is part of the Testdata
try reader.open("rgbcube.czi")
let statistics = try reader.loadStatistics()

var dimCoords = Coordinate()
for dimbounds in statistics.dimBounds {
    // this is where specific settings for dimensions like T or Z would be set
    dimCoords.coords[dimbounds.dimension] = 0
}

// this array contains a Rect per Scene. If the image has no scenes, index 0 always contains the bounds of the full image
let bounds =  statistics.boundsPerScene[0]!

let result = try reader.getCompositeImage(coordinates: dimCoords, roi: bounds, scale: 1.0)
// result is a CGImage that can then be displayed, saved, etc.
```

## Building
Building this lib currently expects a custom-built `.xcframework` of libCZIstatic. A build script has not yet been created and is left as an exercise to the reader.