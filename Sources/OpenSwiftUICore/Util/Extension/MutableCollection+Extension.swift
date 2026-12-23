//
//  MutableCollection+Extension.swift
//  OpenSwiftUICore
//
//  Audited for 6.5.4
//  Author: Implmeneted by Copilot

public import Foundation

@available(OpenSwiftUI_v1_0, *)
extension RangeReplaceableCollection where Self: MutableCollection {
    public mutating func remove(atOffsets offsets: IndexSet) {
        guard !offsets.isEmpty else { return }
        let partitionIndex = halfStablePartitionByOffset { offset in
            offsets.contains(offset)
        }
        removeSubrange(partitionIndex...)
    }
}

extension RangeReplaceableCollection {
    package mutating func _remove(atOffsets offsets: IndexSet) {
        guard !offsets.isEmpty else { return }
        
        let ranges = offsets.rangeView.reversed()
        
        for range in ranges {
            let startOffset = range.lowerBound
            let endOffset = range.upperBound
            
            guard startOffset >= 0 && startOffset < count else { continue }
            guard endOffset > startOffset && endOffset <= count else { continue }
            
            let startIndex = index(self.startIndex, offsetBy: startOffset)
            let endIndex = index(self.startIndex, offsetBy: endOffset)
            
            removeSubrange(startIndex..<endIndex)
        }
    }
}

extension Collection {
    package func firstIndexByOffset(where predicate: (Int) throws -> Bool) rethrows -> (Index, Int)? {
        var offset = 0
        var currentIndex = startIndex
        
        while currentIndex != endIndex {
            if try predicate(offset) {
                return (currentIndex, offset)
            }
            formIndex(after: &currentIndex)
            offset += 1
        }
        
        return nil
    }
}

extension MutableCollection {
    package mutating func halfStablePartitionByOffset(isSuffixElementAtOffset: (Int) throws -> Bool) rethrows -> Index {
        guard !isEmpty else { return startIndex }
        
        var writeIndex = startIndex
        var offset = 0
        
        for readIndex in indices {
            let shouldKeep = try !isSuffixElementAtOffset(offset)
            if shouldKeep {
                if writeIndex != readIndex {
                    swapAt(writeIndex, readIndex)
                }
                formIndex(after: &writeIndex)
            }
            offset += 1
        }
        
        return writeIndex
    }
}

@available(OpenSwiftUI_v1_0, *)
extension MutableCollection {
    // Darling: declared on every MutableCollection, as SwiftUI does (applications bind
    // MutableCollection.move(fromOffsets:toOffset:) with no constraint), and done in place: the elements before
    // the destination are stably partitioned with the moved ones last, the elements from the destination on with
    // the moved ones first, so the moved elements end up together, in their order, before the element that was at
    // the destination. Offsets out of range are ignored.
    public mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let n = count
        guard !source.isEmpty, destination >= 0, destination <= n else { return }
        let split = index(startIndex, offsetBy: destination)
        _ = _stablePartition(startIndex..<split, count: destination, startOffset: 0) { source.contains($0) }
        _ = _stablePartition(split..<endIndex, count: n - destination, startOffset: destination) { !source.contains($0) }
    }

    // Stable partition of range (count elements, the first at offset startOffset of the collection): the elements whose
    // offset does not satisfy isSecond keep their order at the front, the others keep their order after them. Returns
    // the index of the first element of the second group. The predicate is asked about each element once, before the
    // element is moved.
    private mutating func _stablePartition(_ range: Range<Index>, count n: Int, startOffset: Int,
                                           isSecond: (Int) -> Bool) -> Index {
        if n == 0 { return range.lowerBound }
        if n == 1 { return isSecond(startOffset) ? range.lowerBound : range.upperBound }
        let half = n / 2
        let middle = index(range.lowerBound, offsetBy: half)
        let left = _stablePartition(range.lowerBound..<middle, count: half, startOffset: startOffset, isSecond: isSecond)
        let right = _stablePartition(middle..<range.upperBound, count: n - half, startOffset: startOffset + half, isSecond: isSecond)
        return _rotate(left..<right, toStartAt: middle)
    }

    // Rotates range so that the element at middle comes first; returns the new index of the element that was first.
    private mutating func _rotate(_ range: Range<Index>, toStartAt middle: Index) -> Index {
        if middle == range.lowerBound { return range.upperBound }
        if middle == range.upperBound { return range.lowerBound }
        let result = index(range.lowerBound, offsetBy: distance(from: middle, to: range.upperBound))
        var first = range.lowerBound, mid = middle, next = middle
        while first != next {
            swapAt(first, next)
            formIndex(after: &first)
            formIndex(after: &next)
            if next == range.upperBound {
                next = mid
            } else if first == mid {
                mid = next
            }
        }
        return result
    }
}

extension MutableCollection where Self: RangeReplaceableCollection {
    @discardableResult
    package mutating func stablePartitionByOffset(
        in range: Range<Index>,
        startOffset: Int,
        isSuffixElementAtOffset: (Int) throws -> Bool
    ) rethrows -> Index {
        guard range.lowerBound != range.upperBound else { return range.lowerBound }
        
        var writeIndex = range.lowerBound
        var currentIndex = range.lowerBound
        var offset = startOffset
        
        while currentIndex != range.upperBound {
            let shouldKeep = try !isSuffixElementAtOffset(offset)
            if shouldKeep {
                if writeIndex != currentIndex {
                    swapAt(writeIndex, currentIndex)
                }
                formIndex(after: &writeIndex)
            }
            formIndex(after: &currentIndex)
            offset += 1
        }
        
        return writeIndex
    }

    package mutating func stablePartitionByOffset(
        in range: Range<Index>,
        startOffset: Int,
        count n: Int,
        isSuffixElementAtOffset: (Int) throws -> Bool
    ) rethrows -> Index {
        guard n > 0 else { return range.lowerBound }
        guard range.lowerBound != range.upperBound else { return range.lowerBound }
        
        let endIndex = index(range.lowerBound, offsetBy: Swift.min(n, distance(from: range.lowerBound, to: range.upperBound)))
        let subRange = range.lowerBound..<endIndex
        
        return try stablePartitionByOffset(
            in: subRange,
            startOffset: startOffset,
            isSuffixElementAtOffset: isSuffixElementAtOffset
        )
    }

    @discardableResult
    package mutating func rotate(
        in range: Range<Index>,
        shiftingToStart middle: Index
    ) -> Index {
        guard range.lowerBound != range.upperBound else { return range.lowerBound }
        guard middle != range.lowerBound && middle != range.upperBound else { return middle }
        
        let firstHalf = range.lowerBound..<middle
        let secondHalf = middle..<range.upperBound
        
        guard !firstHalf.isEmpty && !secondHalf.isEmpty else { return middle }
        
        var result = middle
        var currentRange = range
        var currentMiddle = middle
        
        while currentRange.lowerBound != currentRange.upperBound && currentMiddle != currentRange.lowerBound {
            let (newMiddle, newEnd) = _swapNonemptySubrangePrefixes(
                currentRange.lowerBound..<currentMiddle,
                currentMiddle..<currentRange.upperBound
            )
            
            if distance(from: currentRange.lowerBound, to: newMiddle) < distance(from: newMiddle, to: newEnd) {
                currentRange = newMiddle..<currentRange.upperBound
                currentMiddle = newEnd
            } else {
                currentRange = currentRange.lowerBound..<newMiddle
                result = currentRange.lowerBound
            }
        }
        
        return result
    }

    package mutating func _swapNonemptySubrangePrefixes(
        _ lhs: Range<Index>,
        _ rhs: Range<Index>
    ) -> (Index, Index) {
        let lhsCount = distance(from: lhs.lowerBound, to: lhs.upperBound)
        let rhsCount = distance(from: rhs.lowerBound, to: rhs.upperBound)
        let swapCount = Swift.min(lhsCount, rhsCount)

        var lhsIndex = lhs.lowerBound
        var rhsIndex = rhs.lowerBound
        
        for _ in 0..<swapCount {
            swapAt(lhsIndex, rhsIndex)
            formIndex(after: &lhsIndex)
            formIndex(after: &rhsIndex)
        }
        
        return (lhsIndex, rhsIndex)
    }
}
