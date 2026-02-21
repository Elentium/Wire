## 0.0.4:
- Big reliability improvement
- `disconnectAll` now also iterates through every node and sets `connected` to false
- Micro optimizations & code quality improvements

## 0.0.3:
- Fixed `disconnectAll` not cleaning `Tail` reference
- Added `fireSafe` method

## 0.0.2:
- Fixed issue where if one connection disconnects the next connection during fire, it will error
- Made so that connections are called in the order they are connected

## 0.0.1:
- Release