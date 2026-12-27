//
//  Shader.swift
//  OpenSwiftUICore
//
//  Audited for 6.5.4
//  Status: WIP

public import Foundation
package import OpenCoreGraphicsShims
// package import OpenRenderBoxShims

// MARK: - ShaderLibrary

/// A Metal shader library.
///
/// Every member of a library is a ``ShaderFunction`` that refers to the
/// stitchable function with the member's name.
@available(OpenSwiftUI_v5_0, *)
@dynamicMemberLookup
public struct ShaderLibrary: Equatable, Sendable {
    private final class Source: Sendable {
        let url: URL

        init(url: URL) {
            self.url = url
        }
    }

    private let source: Source

    /// Creates a library from the precompiled Metal library at `url`.
    ///
    /// The file isn't read here: a library that can't be loaded makes
    /// ``Shader/compile(as:)`` throw.
    public init(url: URL) {
        source = Source(url: url)
    }

    /// Returns the function of the library that is called `name`.
    public subscript(dynamicMember name: String) -> ShaderFunction {
        ShaderFunction(library: self, name: name)
    }

    /// Libraries are equal when they are copies of one value: two libraries
    /// made from the same URL are different.
    public static func == (lhs: ShaderLibrary, rhs: ShaderLibrary) -> Bool {
        lhs.source === rhs.source
    }
}

// MARK: - ShaderFunction

/// A reference to a function in a Metal shader library.
///
/// Call the value with the function's uniform arguments to make a ``Shader``.
@available(OpenSwiftUI_v5_0, *)
@dynamicCallable
public struct ShaderFunction: Equatable, Sendable {
    /// The library that has the function.
    public var library: ShaderLibrary

    /// The name of the function in the library.
    public var name: String

    /// Creates a reference to the function called `name` in `library`.
    public init(library: ShaderLibrary, name: String) {
        self.library = library
        self.name = name
    }

    /// Returns a shader that applies the function to `args`.
    public func dynamicallyCall(withArguments args: [Shader.Argument]) -> Shader {
        Shader(function: self, arguments: args)
    }
}

// MARK: - Shader [WIP]

/// A reference to a function in a Metal shader library, with the values of its
/// uniform arguments.
@available(OpenSwiftUI_v5_0, *)
public struct Shader: Equatable, Sendable {
    /// The function that the shader calls.
    public var function: ShaderFunction

    /// The values of the function's uniform arguments.
    public var arguments: [Shader.Argument]

    /// Creates a shader that calls `function` with `arguments`.
    public init(function: ShaderFunction, arguments: [Shader.Argument]) {
        self.function = function
        self.arguments = arguments
    }

    // MARK: - Shader.Argument

    /// The value of a uniform argument of a shader function.
    public struct Argument: Equatable, Sendable {
        private enum Storage: Equatable, Sendable {
            case float(Float)
            case float3(Float, Float, Float)
            case float4(Float, Float, Float, Float)
            case floatArray([Float])
        }

        private let storage: Storage

        /// Returns the MSL value `float(x)`.
        @_alwaysEmitIntoClient
        public static func float<T>(_ x: T) -> Shader.Argument where T: BinaryFloatingPoint {
            _float(Float(x))
        }

        /// Returns the MSL value `float3(x, y, z)`.
        @_alwaysEmitIntoClient
        public static func float3<T>(_ x: T, _ y: T, _ z: T) -> Shader.Argument where T: BinaryFloatingPoint {
            _float3(Float(x), Float(y), Float(z))
        }

        /// Returns the MSL value `float4(x, y, z, w)`.
        @_alwaysEmitIntoClient
        public static func float4<T>(_ x: T, _ y: T, _ z: T, _ w: T) -> Shader.Argument where T: BinaryFloatingPoint {
            _float4(Float(x), Float(y), Float(z), Float(w))
        }

        /// Returns the elements of `array`, which an MSL function takes as the
        /// two parameters `device const float *ptr, int count`.
        public static func floatArray(_ array: [Float]) -> Shader.Argument {
            Argument(storage: .floatArray(array))
        }

        public static func _float(_ x: Float) -> Shader.Argument {
            Argument(storage: .float(x))
        }

        public static func _float3(_ x: Float, _ y: Float, _ z: Float) -> Shader.Argument {
            Argument(storage: .float3(x, y, z))
        }

        public static func _float4(_ x: Float, _ y: Float, _ z: Float, _ w: Float) -> Shader.Argument {
            Argument(storage: .float4(x, y, z, w))
        }
    }

    // MARK: - Shader.UsageType

    /// The ways a shader can be used to render.
    @available(OpenSwiftUI_v6_0, *)
    public struct UsageType: Hashable, Sendable {
        private enum Kind {
            case layerEffect
        }

        private let kind: Kind

        /// The shader is used as a layer effect.
        public static let layerEffect: Shader.UsageType = .init(kind: .layerEffect)
    }

    private struct CompileError: LocalizedError {
        let name: String

        var errorDescription: String? {
            "The Metal function \(name) can't be compiled: function stitching isn't supported"
        }
    }

    /// Compiles the shader's function ahead of its first use.
    ///
    /// This always throws for now. To run a stitchable function, a function
    /// that calls it with the shader's arguments has to be made at run time,
    /// and Darling's Metal has no stitched libraries
    /// (`makeLibrary(stitchedDescriptor:)`) to make one with.
    ///
    /// - Parameter type: How the shader is going to be used.
    /// - Throws: An error that says why the function can't be compiled.
    @available(OpenSwiftUI_v6_0, *)
    public func compile(as type: Shader.UsageType) async throws {
        throw CompileError(name: function.name)
    }

    // MARK: - Shader.Options

    package struct Options: OptionSet {
        package let rawValue: UInt32

        package init(rawValue: UInt32) {
            self.rawValue = rawValue
        }

        package static let dithersColor: Options = .init(rawValue: 1 << 0)

        package static let colorFilter: Options = .init(rawValue: 1 << 1)

        package static let distortionFilter: Options = .init(rawValue: 1 << 2)

        package static let alphaOnlyLayer: Options = .init(rawValue: 1 << 3)
    }

    // MARK: - Shader.ResolvedShader

    package struct ResolvedShader {
        package var rbShader: ORBShader?

        package var maxSampleOffset: CGSize

        package var options: Options

        package init(
            rbShader: ORBShader? = nil,
            maxSampleOffset: CGSize,
            options: Shader.Options
        ) {
            self.rbShader = rbShader
            self.maxSampleOffset = maxSampleOffset
            self.options = options
        }
    }
}

// FIXME: RB
package class ORBShader {}

// MARK: - Shader + ShapeStyle

/// A shape or text with a shader as its style draws nothing for now, but keeps its size.
///
/// To draw it, the function has to be called for every pixel with the shader's
/// arguments, which needs the same stitched Metal function that
/// ``Shader/compile(as:)`` can't make yet, and a drawing pass that puts its
/// result inside the shape.
@available(OpenSwiftUI_v5_0, *)
extension Shader: ShapeStyle, PrimitiveShapeStyle {
    public func _apply(to shape: inout _ShapeStyle_Shape) {
        // Not leaving the shape alone: text without a style would be drawn in the default color.
        Color.Resolved.clear._apply(to: &shape)
    }
}

// MARK: - ShaderLayerEffect

package struct ShaderLayerEffect: RendererEffect {
    package var isEnabled: Bool

    package init(isEnabled: Bool) {
        self.isEnabled = isEnabled
    }

    package func effectValue(size: CGSize) -> DisplayList.Effect {
        // No shader can be run here yet, see Shader.compile(as:), so the content is drawn as it is: the view stays
        // usable without its filter. macOS draws nothing for a shader that it can't compile (a missing library or
        // function), which can't be told apart here from a shader that only Darling can't run.
        .identity
    }
}

// MARK: - View + layerEffect

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Returns a view that applies `shader` as a filter to the raster layer
    /// made from this view.
    ///
    /// No shader can be run yet, so the view is drawn without the effect: see
    /// ``Shader/compile(as:)``.
    ///
    /// - Parameters:
    ///   - shader: The shader to apply.
    ///   - maxSampleOffset: The largest distance in each axis between a pixel
    ///     and the positions of the layer that the shader samples for it.
    ///   - isEnabled: Whether the effect is applied.
    nonisolated public func layerEffect(
        _ shader: Shader,
        maxSampleOffset: CGSize,
        isEnabled: Bool = true
    ) -> some View {
        modifier(ShaderLayerEffect(isEnabled: isEnabled))
    }
}
