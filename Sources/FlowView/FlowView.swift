import AppKit

open class FlowView: NSView {
    private static let defaultHorizontalAlignment: HorizontalAlignment = .center
    private static let defaultVerticalAlignment: VerticalAlignment = .center
    private static let defaultHorizontalSpacing: CGFloat = 0
    private static let defaultVerticalSpacing: CGFloat = 0
    private static let constraintIdentifierPrefix = "FlowView"

    private enum ConstraintPairType {
        case topEdge
        case bottomEdge
        case leadingEdge
        case trailingEdge
        case horizontalAjoining
        case verticalAjoining
    }

    private enum ElasticConstraintRelation {
        case greaterThanOrEqual
        case lessThanOrEqual

        var autoLayoutRelation: NSLayoutConstraint.Relation {
            switch self {
            case .greaterThanOrEqual:
                return .greaterThanOrEqual
            case .lessThanOrEqual:
                return .lessThanOrEqual
            }
        }
    }

    @MainActor
    private class ConstraintPair {
        private let elasticConstraint: NSLayoutConstraint
        private let fixedConstraint: NSLayoutConstraint

        var fixedPriority: NSLayoutConstraint.Priority {
            get {
                return self.fixedConstraint.priority
            }
            set {
                self.fixedConstraint.priority = newValue
            }
        }

        init(elasticConstraint: NSLayoutConstraint, fixedConstraint: NSLayoutConstraint, identifier: String) {
            self.elasticConstraint = elasticConstraint
            self.fixedConstraint = fixedConstraint

            elasticConstraint.identifier = "\(identifier).Elastic"
            fixedConstraint.identifier = "\(identifier).Fixed"

            NSLayoutConstraint.activate([elasticConstraint, fixedConstraint])
        }

        func matches<AnchorType: AnyObject>(
            firstAnchor: NSLayoutAnchor<AnchorType>,
            secondAnchor: NSLayoutAnchor<AnchorType>,
            elasticRelation: ElasticConstraintRelation
        ) -> Bool {
            return
                self.elasticConstraint.firstAnchor === firstAnchor &&
                self.fixedConstraint.firstAnchor === firstAnchor &&
                self.elasticConstraint.secondAnchor === secondAnchor &&
                self.fixedConstraint.secondAnchor === secondAnchor &&
                self.elasticConstraint.relation == elasticRelation.autoLayoutRelation
        }

        func setConstant(_ constant: CGFloat) {
            self.elasticConstraint.constant = constant
            self.fixedConstraint.constant = constant
        }

        func deactivate() {
            NSLayoutConstraint.deactivate([self.elasticConstraint, self.fixedConstraint])
        }
    }

    @MainActor
    private struct ArrangedViewConstraints {
        var top: ConstraintPair?
        var bottom: ConstraintPair?
        var leading: ConstraintPair?
        var trailing: ConstraintPair?

        func deactivateAll() {
            let keyPaths: [WritableKeyPath<ArrangedViewConstraints, ConstraintPair?>] = [
                \.top,
                \.bottom,
                \.leading,
                \.trailing,
            ]
            for keyPath in keyPaths {
                if let pair = self[keyPath: keyPath] {
                    pair.deactivate()
                }
            }
        }
    }

    public enum HorizontalAlignment {
        case leading
        case trailing
        case center
    }

    public enum VerticalAlignment {
        case top
        case bottom
        case center
    }

    @MainActor
    public struct Configuration {
        public var horizontalAlignment: HorizontalAlignment = FlowView.defaultHorizontalAlignment
        public var verticalAlignment: VerticalAlignment = FlowView.defaultVerticalAlignment
        public var gapBetweenHorizontallyAdjacentViews: CGFloat = FlowView.defaultHorizontalSpacing
        public var gapBetweenVerticallyAdjacentViews: CGFloat = FlowView.defaultVerticalSpacing

        public init() {}
    }

    public var horizontalAlignment: HorizontalAlignment = FlowView.defaultHorizontalAlignment {
        didSet {
            if horizontalAlignment != oldValue {
                self.needsUpdateConstraints = true
            }
        }
    }

    public var verticalAlignment: VerticalAlignment = FlowView.defaultVerticalAlignment {
        didSet {
            if verticalAlignment != oldValue {
                self.needsUpdateConstraints = true
            }
        }
    }

    public var gapBetweenHorizontallyAdjacentViews: CGFloat = FlowView.defaultHorizontalSpacing {
        didSet {
            if gapBetweenHorizontallyAdjacentViews != oldValue {
                self.needsUpdateConstraints = true
            }
        }
    }

    public var gapBetweenVerticallyAdjacentViews: CGFloat = FlowView.defaultVerticalSpacing {
        didSet {
            if gapBetweenVerticallyAdjacentViews != oldValue {
                self.needsUpdateConstraints = true
            }
        }
    }

    private var layoutConstraints: [IndexPath: ArrangedViewConstraints] = [:]
    public private(set) var arrangedSubviews: [NSView] = []

    public override init(frame: NSRect) {
        super.init(frame: frame)

        self.translatesAutoresizingMaskIntoConstraints = false
    }

    public required init?(coder: NSCoder) {
        fatalError("init?(coder:) is not implemented")
    }

    public convenience init(configuration: Configuration) {
        self.init(frame: .zero)

        self.horizontalAlignment = configuration.horizontalAlignment
        self.verticalAlignment = configuration.verticalAlignment
        self.gapBetweenHorizontallyAdjacentViews = configuration.gapBetweenHorizontallyAdjacentViews
        self.gapBetweenVerticallyAdjacentViews = configuration.gapBetweenVerticallyAdjacentViews
    }

    public convenience init(arrangedSubviews: [NSView], configuration: Configuration? = nil) {
        if let configuration = configuration {
            self.init(configuration: configuration)
        } else {
            self.init(frame: .zero)
        }

        for view in arrangedSubviews {
            self.addArrangedSubview(view)
        }
    }

    public func addArrangedSubview(_ view: NSView) {
        self.arrangedSubviews.append(view)
        self.addSubview(view)
        view.translatesAutoresizingMaskIntoConstraints = false
        self.needsUpdateConstraints = true
    }

    public func insertArrangedSubview(_ view: NSView, at index: Int) {
        self.arrangedSubviews.insert(view, at: index)
        self.addSubview(view)
        view.translatesAutoresizingMaskIntoConstraints = false
        self.needsUpdateConstraints = true
    }

    public func removeArrangedSubview(_ view: NSView) {
        if let index = self.arrangedSubviews.firstIndex(of: view) {
            self.arrangedSubviews.remove(at: index)
            self.needsUpdateConstraints = true
        }
    }

    public func completelyRemoveArrangedSubview(_ view: NSView) {
        self.removeArrangedSubview(view)
        view.removeFromSuperview()
    }

    public func hideArrangedSubview(_ view: NSView) {
        guard self.arrangedSubviews.contains(view), !view.isHidden else {
            return
        }
        view.isHidden = true
        self.needsUpdateConstraints = true
    }

    public func unhideArrangedSubview(_ view: NSView) {
        guard self.arrangedSubviews.contains(view), view.isHidden else {
            return
        }
        view.isHidden = false
        self.needsUpdateConstraints = true
    }

    public func setIsHidden(_ isHidden: Bool, for arrangedSubview: NSView) {
        guard self.arrangedSubviews.contains(arrangedSubview), arrangedSubview.isHidden != isHidden else {
            return
        }
        arrangedSubview.isHidden = isHidden
        self.needsUpdateConstraints = true
    }

    open override func resizeSubviews(withOldSize oldSize: NSSize) {
        super.resizeSubviews(withOldSize: oldSize)

        self.needsUpdateConstraints = true
    }

    open override func updateConstraints() {
        let availableWidth = self.bounds.width
        let groupedViews = self.groupViews(self.arrangedSubviews, availableWidth: availableWidth)

        self.removeConstraintsForGroups(from: groupedViews.count)

        var previousGroupLargestView: NSView?

        for (groupIndex, views) in groupedViews.enumerated() {
            self.removeConstraintsForViews(in: groupIndex, from: views.count)

            let isFirstGroup = groupIndex == groupedViews.startIndex
            let isLastGroup = groupIndex == (groupedViews.endIndex - 1)

            var combinedWidth: CGFloat = 0
            var largestHeight: CGFloat = 0
            var largestView: NSView?

            for (view, size) in views {
                combinedWidth += size.width
                if size.height > largestHeight {
                    largestHeight = size.height
                    largestView = view
                }
            }

            let groupWidth = combinedWidth + (CGFloat(views.count - 1) * self.gapBetweenHorizontallyAdjacentViews)

            let leadingInset: CGFloat?
            let trailingInset: CGFloat?
            switch self.horizontalAlignment {
            case .leading:
                leadingInset = nil
                trailingInset = availableWidth - groupWidth
            case .center:
                let inset = (availableWidth - groupWidth) / 2
                leadingInset = inset
                trailingInset = inset
            case .trailing:
                leadingInset = availableWidth - groupWidth
                trailingInset = nil
            }

            for (viewIndex, (view, size)) in views.enumerated() {
                let indexPath = IndexPath(item: viewIndex, group: groupIndex)
                let isFirstInGroup = viewIndex == views.startIndex
                let isLastInGroup = viewIndex == (views.endIndex - 1)

                if isFirstInGroup {
                    self.ensureLeadingEdgeConstraints(for: view, at: indexPath, inset: leadingInset)
                }

                if isLastInGroup {
                    self.ensureTrailingEdgeConstraints(for: view, at: indexPath, inset: trailingInset)
                }

                let needsHorizontalAjoiningConstraint =
                    (self.horizontalAlignment == .trailing && !isLastInGroup) ||
                    (self.horizontalAlignment != .trailing && !isFirstInGroup)

                if needsHorizontalAjoiningConstraint {
                    let horizontalAjoiningIndex = self.horizontalAlignment == .trailing ? viewIndex + 1 : viewIndex - 1

                    if let ajoiningView = views.element(at: horizontalAjoiningIndex)?.0 {
                        self.ensureHorizontalAjoiningConstraints(
                            for: view,
                            at: indexPath,
                            ajoiningView: ajoiningView,
                            totalViewsInGroup: views.count
                        )
                    } else {
                        assertionFailure("No horizontally ajoining view to ajoin!")
                    }
                }

                if isFirstGroup {
                    self.ensureTopEdgeConstraints(
                        for: view,
                        at: indexPath,
                        height: size.height,
                        largestHeightInGroup: largestHeight
                    )
                }

                if isLastGroup {
                    self.ensureBottomEdgeConstraints(
                        for: view,
                        at: indexPath,
                        height: size.height,
                        largestHeightInGroup: largestHeight
                    )
                }

                if !isFirstGroup {
                    if let ajoiningView = previousGroupLargestView {
                        self.ensureVerticalAjoiningConstraints(
                            for: view,
                            at: indexPath,
                            height: size.height,
                            ajoiningView: ajoiningView,
                            largestHeightInGroup: largestHeight
                        )
                    } else {
                        assertionFailure("No vertically ajoining view to ajoin!")
                    }
                }
            }

            previousGroupLargestView = largestView
        }

        super.updateConstraints()
    }

    private func ensureVerticalAjoiningConstraints(
        for view: NSView,
        at indexPath: IndexPath,
        height: CGFloat,
        ajoiningView previousView: NSView,
        largestHeightInGroup: CGFloat
    ) {
        let constant: CGFloat
        let fixedPriority: NSLayoutConstraint.Priority

        switch self.verticalAlignment {
        case .top:
            constant = 0
            fixedPriority = .init(rawValue: (749.99 - (0.01 * Float(indexPath.group))))
        case .center:
            constant = ((largestHeightInGroup - height) / 2) + self.gapBetweenVerticallyAdjacentViews
            fixedPriority = .init(rawValue: (749.99 - (0.01 * Float(indexPath.group))))
        case .bottom:
            constant = largestHeightInGroup - height + self.gapBetweenVerticallyAdjacentViews
            fixedPriority = .init(rawValue: (749.99 - (0.01 * Float(indexPath.group))))
        }

        let previousViewIndexPath = IndexPath(item: indexPath.item, group: indexPath.group - 1)

        self.removeConstraintPair(for: \.bottom, at: previousViewIndexPath)
        self.upsertConstraintPair(
            for: \.top,
            at: indexPath,
            firstAnchor: view.topAnchor,
            secondAnchor: previousView.bottomAnchor,
            constant: constant,
            elasticRelation: .greaterThanOrEqual,
            fixedPriority: fixedPriority,
            identifier: Self.identifier(forConstraintsOfType: .verticalAjoining, at: indexPath)
        )
    }

    private func ensureBottomEdgeConstraints(
        for view: NSView,
        at indexPath: IndexPath,
        height: CGFloat,
        largestHeightInGroup: CGFloat
    ) {
        let constant: CGFloat

        switch self.verticalAlignment {
        case .top:
            constant = largestHeightInGroup - height
        case .center:
            constant = (largestHeightInGroup - height) / 2
        case .bottom:
            constant = 0
        }

        self.upsertConstraintPair(
            for: \.bottom,
            at: indexPath,
            firstAnchor: view.bottomAnchor,
            secondAnchor: self.bottomAnchor,
            constant: constant,
            elasticRelation: .lessThanOrEqual,
            fixedPriority: .init(rawValue: 250),
            identifier: Self.identifier(forConstraintsOfType: .bottomEdge, at: indexPath)
        )
    }

    private func ensureTopEdgeConstraints(
        for view: NSView,
        at indexPath: IndexPath,
        height: CGFloat,
        largestHeightInGroup: CGFloat
    ) {
        let constant: CGFloat

        switch self.verticalAlignment {
        case .top:
            constant = 0
        case .center:
            constant = (largestHeightInGroup - height) / 2
        case .bottom:
            constant = largestHeightInGroup - height
        }

        self.upsertConstraintPair(
            for: \.top,
            at: indexPath,
            firstAnchor: view.topAnchor,
            secondAnchor: self.topAnchor,
            constant: constant,
            elasticRelation: .greaterThanOrEqual,
            fixedPriority: .init(rawValue: 750),
            identifier: Self.identifier(forConstraintsOfType: .topEdge, at: indexPath)
        )
    }

    private func ensureHorizontalAjoiningConstraints(
        for view: NSView,
        at indexPath: IndexPath,
        ajoiningView previousView: NSView,
        totalViewsInGroup: Int
    ) {
        let secondAnchorViewIndexPath: IndexPath
        let constraintPairIndexPath: IndexPath
        let firstAnchor: NSLayoutAnchor<NSLayoutXAxisAnchor>
        let secondAnchor: NSLayoutAnchor<NSLayoutXAxisAnchor>
        let fixedPriority: NSLayoutConstraint.Priority

        switch self.horizontalAlignment {
        case .leading, .center:
            secondAnchorViewIndexPath = IndexPath(item: indexPath.item - 1, group: indexPath.group)
            constraintPairIndexPath = indexPath
            firstAnchor = view.leadingAnchor
            secondAnchor = previousView.trailingAnchor
            fixedPriority = .init(rawValue: (749.99 - (0.01 * Float(indexPath.item))))
        case .trailing:
            secondAnchorViewIndexPath = indexPath
            constraintPairIndexPath = IndexPath(item: indexPath.item + 1, group: indexPath.group)
            firstAnchor = previousView.leadingAnchor
            secondAnchor = view.trailingAnchor
            let reverseIndex = Float(totalViewsInGroup - indexPath.item - 1)
            fixedPriority = .init(rawValue: (749.99 - (0.01 * reverseIndex)))
        }

        self.removeConstraintPair(for: \.trailing, at: secondAnchorViewIndexPath)
        self.upsertConstraintPair(
            for: \.leading,
            at: constraintPairIndexPath,
            firstAnchor: firstAnchor,
            secondAnchor: secondAnchor,
            constant: self.gapBetweenHorizontallyAdjacentViews,
            elasticRelation: .greaterThanOrEqual,
            fixedPriority: fixedPriority,
            identifier: Self.identifier(forConstraintsOfType: .horizontalAjoining, at: constraintPairIndexPath)
        )
    }

    private func ensureTrailingEdgeConstraints(for view: NSView, at indexPath: IndexPath, inset: CGFloat? = nil) {
        let effectiveInset = inset ?? 0

        self.upsertConstraintPair(
            for: \.trailing,
            at: indexPath,
            firstAnchor: view.trailingAnchor,
            secondAnchor: self.trailingAnchor,
            constant: -effectiveInset,
            elasticRelation: .lessThanOrEqual,
            fixedPriority: .init(rawValue: self.horizontalAlignment == .trailing ? 750 : 250),
            identifier: Self.identifier(forConstraintsOfType: .trailingEdge, at: indexPath)
        )
    }

    private func ensureLeadingEdgeConstraints(for view: NSView, at indexPath: IndexPath, inset: CGFloat? = nil) {
        self.upsertConstraintPair(
            for: \.leading,
            at: indexPath,
            firstAnchor: view.leadingAnchor,
            secondAnchor: self.leadingAnchor,
            constant: inset ?? 0,
            elasticRelation: .greaterThanOrEqual,
            fixedPriority: .init(rawValue: self.horizontalAlignment == .trailing ? 250 : 750),
            identifier: Self.identifier(forConstraintsOfType: .leadingEdge, at: indexPath)
        )
    }

    private func upsertConstraintPair<AnchorType: AnyObject>(
        for edge: WritableKeyPath<ArrangedViewConstraints, ConstraintPair?>,
        at indexPath: IndexPath,
        firstAnchor: NSLayoutAnchor<AnchorType>,
        secondAnchor: NSLayoutAnchor<AnchorType>,
        constant: CGFloat,
        elasticRelation: ElasticConstraintRelation,
        fixedPriority: NSLayoutConstraint.Priority,
        identifier: String
    ) {
        if let constraintPair = self.layoutConstraints[indexPath]?[keyPath: edge] {
            if constraintPair.matches(
                firstAnchor: firstAnchor,
                secondAnchor: secondAnchor,
                elasticRelation: elasticRelation
            ) {
                constraintPair.setConstant(constant)
                constraintPair.fixedPriority = fixedPriority
                return
            }

            constraintPair.deactivate()
        }

        let constraintPair = self.makeConstraintPair(
            firstAnchor: firstAnchor,
            secondAnchor: secondAnchor,
            constant: constant,
            elasticRelation: elasticRelation,
            fixedPriority: fixedPriority,
            identifier: identifier
        )

        var constraints = self.layoutConstraints[indexPath] ?? .init()
        constraints[keyPath: edge] = constraintPair
        self.layoutConstraints[indexPath] = constraints
    }

    private func makeConstraintPair<AnchorType: AnyObject>(
        firstAnchor: NSLayoutAnchor<AnchorType>,
        secondAnchor: NSLayoutAnchor<AnchorType>,
        constant: CGFloat,
        elasticRelation: ElasticConstraintRelation,
        fixedPriority: NSLayoutConstraint.Priority,
        identifier: String
    ) -> ConstraintPair {
        let fixedConstraint = firstAnchor.constraint(equalTo: secondAnchor, constant: constant)
        let elasticConstraint: NSLayoutConstraint
        switch elasticRelation {
        case .lessThanOrEqual:
            elasticConstraint = firstAnchor.constraint(lessThanOrEqualTo: secondAnchor, constant: constant)
        case .greaterThanOrEqual:
            elasticConstraint = firstAnchor.constraint(greaterThanOrEqualTo: secondAnchor, constant: constant)
        }
        fixedConstraint.priority = fixedPriority
        return ConstraintPair(
            elasticConstraint: elasticConstraint,
            fixedConstraint: fixedConstraint,
            identifier: identifier
        )
    }

    private func removeConstraintPair(
        for edge: WritableKeyPath<ArrangedViewConstraints, ConstraintPair?>,
        at indexPath: IndexPath
    ) {
        guard let constraintPair = self.layoutConstraints[indexPath]?[keyPath: edge] else {
            return
        }

        constraintPair.deactivate()
        self.layoutConstraints[indexPath]?[keyPath: edge] = nil
    }

    private func removeConstraintsForViews(in groupIndex: Int, from startingIndex: Int) {
        self.layoutConstraints.keys
            .filter { $0.group == groupIndex && $0.item >= startingIndex }
            .compactMap { self.layoutConstraints.removeValue(forKey: $0) }
            .forEach { $0.deactivateAll() }
    }

    private func removeConstraintsForGroups(from startingIndex: Int) {
        self.layoutConstraints.keys
            .filter { $0.group >= startingIndex }
            .compactMap { self.layoutConstraints.removeValue(forKey: $0) }
            .forEach { $0.deactivateAll() }
    }

    private func groupViews(_ views: [NSView], availableWidth: CGFloat) -> [[(NSView, NSSize)]] {
        var groupedViews: [[(NSView, NSSize)]] = []
        var currentGroup: [(NSView, NSSize)] = []
        var currentGroupWidth: CGFloat = 0

        let visibleViews = views.filter { !$0.isHidden }

        for view in visibleViews {
            let size = view.fittingSize

            let spaceBeforeView = currentGroup.isEmpty ? 0 : self.gapBetweenHorizontallyAdjacentViews
            let spaceNeeded = spaceBeforeView + size.width
            let spaceRemaining = availableWidth - currentGroupWidth

            if !currentGroup.isEmpty, spaceNeeded > spaceRemaining {
                groupedViews.append(currentGroup)
                currentGroup = [(view, size)]
                currentGroupWidth = size.width
                continue
            }

            currentGroup.append((view, size))
            currentGroupWidth += spaceNeeded
        }

        if !currentGroup.isEmpty {
            groupedViews.append(currentGroup)
        }

        return groupedViews
    }

    private static func identifier(
        forConstraintsOfType constraintsType: ConstraintPairType,
        at indexPath: IndexPath
    ) -> String {
        let constraintPart: String
        switch constraintsType {
        case .topEdge:
            constraintPart = "Edge.Top"
        case .bottomEdge:
            constraintPart = "Edge.Bottom"
        case .leadingEdge:
            constraintPart = "Edge.Leading"
        case .trailingEdge:
            constraintPart = "Edge.Trailing"
        case .horizontalAjoining:
            constraintPart = "Group.\(indexPath.group).Horizontal.\(indexPath.item)"
        case .verticalAjoining:
            constraintPart = "Group.\(indexPath.group).Vertical.\(indexPath.item)"
        }
        return "\(Self.constraintIdentifierPrefix).\(constraintPart)"
    }

    public static func height(
        withItemSizes itemSizes: [CGSize],
        width: CGFloat,
        configuration: Configuration
    ) -> CGFloat {
        guard !itemSizes.isEmpty else {
            return 0
        }

        var rows: [[CGSize]] = []
        var currentRow: [CGSize] = []
        var currentRowWidth: CGFloat = 0

        for size in itemSizes {
            let spacingIfNeeded = currentRow.isEmpty ? 0 : configuration.gapBetweenHorizontallyAdjacentViews

            if !currentRow.isEmpty && currentRowWidth + spacingIfNeeded + size.width > width {
                rows.append(currentRow)
                currentRow = [size]
                currentRowWidth = size.width
            } else {
                currentRow.append(size)
                currentRowWidth += spacingIfNeeded + size.width
            }
        }

        if !currentRow.isEmpty {
            rows.append(currentRow)
        }

        let totalHeight = rows.enumerated().reduce(0) { total, enumerated in
            let (index, row) = enumerated
            let rowHeight = row.map { $0.height }.max() ?? 0
            let spacing = index > 0 ? configuration.gapBetweenVerticallyAdjacentViews : 0
            return total + spacing + rowHeight
        }

        return totalHeight
    }
}

private extension Array {
    func element(at index: Self.Index) -> Self.Element? {
        guard self.indices.contains(index) else {
            return nil
        }
        return self[index]
    }
}

private extension IndexPath {
    init(item: Int, group: Int) {
        self.init(item: item, section: group)
    }

    var group: Int {
        return self.section
    }
}
