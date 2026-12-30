// pearOS: the types of a struct's stored properties, for AttributeScope (swift-foundation uses the private
// ReflectionInternal module).  These are the runtime entry points behind Mirror.

private struct FieldMetadata {
    var name: UnsafePointer<CChar>? = nil
    var free: (@convention(c) (UnsafePointer<CChar>?) -> Void)? = nil
    var isStrong = false
    var isVar = false
}

@_silgen_name("swift_reflectionMirror_recursiveCount")
private func recursiveCount(_: Any.Type) -> Int

@_silgen_name("swift_reflectionMirror_recursiveChildMetadata")
private func recursiveChild(_: Any.Type, index: Int, fieldMetadata: UnsafeMutablePointer<FieldMetadata>) -> Any.Type

func _fieldTypes(of type: Any.Type) -> [Any.Type] {
    (0 ..< recursiveCount(type)).map { index in
        var metadata = FieldMetadata()
        defer { metadata.free?(metadata.name) }
        return recursiveChild(type, index: index, fieldMetadata: &metadata)
    }
}
