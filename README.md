# FlowView

A container view for AppKit that wraps subviews when they would exceed the available width.

![Demonstration GIF](.github/main.gif)

FlowView is a great replacement for a regular stack view when you have content that will sometimes but not always
need to span onto multiple lines, something that neither Auto Layout nor regular stack views readily accommodate. Apps
that are localized and/or that support user-configurable text size will often run into this problem.

## Installation

FlowView is installable using Swift Package Manager.

Add to your `package.swift`

```
.package(url: "https://github.com/mikeyclarke/FlowView.git", from: "1.0.0"),
```

Or through the Xcode UI:

- “Add Package Dependency…” (currently available from the File menu or in the right-click menu in the File Navigator)
- Enter the URL of this repository: `https://github.com/mikeyclarke/FlowView.git`
- Choose "Up To Next Major Version": 1.0.0

## Usage

`FlowView` is very similar to and partly reverse engineered from `NSStackView`. Like a stack view it uses Auto Layout
to position subviews and tries to be as efficient as possible whilst doing so. Unlike a stack view it will wrap onto
multiple lines when its subviews would otherwise exceed the available width.

The API is also near-identical to `NSStackView`, with `addArrangedSubview(_:)`, `insertArrangedSubview(_:at:)`,
and `removeArrangedSubview(_:)` methods.

```swift
import FlowView

let subview1 = // …
let subview2 = // …
let subview3 = // …

// Using default initializer
let flowView = FlowView()
flowView.gapBetweenHorizontallyAdjacentViews = 12 // configure as necessary
flowView.addArrangedSubview(subview1)
flowView.addArrangedSubview(subview2)
flowView.addArrangedSubview(subview3)

// Using init(configuration:) convenience initializer
let configuration = FlowView.Configuration()
configuration.gapBetweenHorizontallyAdjacentViews = 12
let flowView = FlowView(configuration: configuration)
flowView.addArrangedSubview(subview1)
flowView.addArrangedSubview(subview2)
flowView.addArrangedSubview(subview3)

// Using init(arrangedSubviews:configuration:) convenience initializer
let configuration = FlowView.Configuration()
configuration.gapBetweenHorizontallyAdjacentViews = 12
let flowView = FlowView(arrangedSubviews: [subview1, subview2, subview3], configuration: configuration)
```

### Showing and hiding subviews

The one behavior of a stack view that it can’t directly replicate is automatically responding to subviews becoming
hidden or unhidden. Presumably Apple uses a private API for this. As a reasonably ergonomic workaround, a flow view
has methods to hide, unhide, and set the hidden state of subviews that should be called instead of directly
manipulating `isHidden` on subviews themselves. If these methods are used the flow view will re-layout its subviews
just like a stack view.

```swift
flowView.hideArrangedSubview(subview1) // hide subview1
flowView.unhideArrangedSubview(subview2) // unhide subview2

let shouldHideSubview3: Bool = // …
flowView.setIsHidden(shouldHideSubview3, for: subview3) // set whether subview3 is hidden
```

### Working with table and collection views

In some cases you might need to calculate the height that a flow view will take up to render its subviews before it’s
actually rendered. For this you can use the static `height(withItemSizes:width:configuration:)` method, passing a
`CGSize` array that represents the expected size of each subview in the same order that the subviews will be added to
the flow view, the available width, and a configuration. For added convenience, you can use a `FlowView.Configuration`
to initialize a flow view itself rather than manually configuring it after initialization. This means that you can
create the configuration once and then use it both to initialize the flow view and every time that you need to query
its expected height.

## Requirements

- macOS 13+

## License

FlowView is available under the MIT license. See [LICENSE](LICENSE) for details.
