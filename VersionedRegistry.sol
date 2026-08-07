// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title IVersionedRegistry
/// @notice Read and write surface shared by tooling and the registry itself.
interface IVersionedRegistry {
    /// @notice Emitted for every stored version.
    /// @param key Record identifier.
    /// @param version Monotonically increasing version, starting at 1.
    /// @param author Account that submitted the value.
    event RecordPut(bytes32 indexed key, uint256 indexed version, address indexed author);

    /// @notice Stores `value` under `key`, returning the new version number.
    function put(bytes32 key, string calldata value) external returns (uint256 version);

    /// @notice Returns the value stored for `key` at `version`.
    function get(bytes32 key, uint256 version) external view returns (string memory value);

    /// @notice Number of versions stored for `key`; zero for unknown keys.
    function versionCount(bytes32 key) external view returns (uint256 count);
}

/// @title VersionedRegistry
/// @notice Append-only key/value store with a monotonically increasing per-key version.
/// @dev Versions start at 1. Version 0 always reverts, so a zero result from
/// `latestVersion` means the key has never been written.
contract VersionedRegistry is IVersionedRegistry {
    /// @notice One immutable entry in a record's history.
    struct Version {
        string value;
        address author;
        uint64 storedAt;
    }

    /// @notice Account allowed to freeze and unfreeze the registry.
    address public immutable admin;

    /// @notice When true, writes revert and reads keep working.
    bool public frozen;

    uint256 private _keyCount;
    mapping(bytes32 => Version[]) private _history;

    /// @notice Emitted whenever the freeze flag changes.
    event FreezeChanged(bool frozen, address indexed by);

    /// @notice Thrown when a non-admin calls an admin function.
    error NotAdmin(address caller);
    /// @notice Thrown when the zero address is supplied where an account is required.
    error ZeroAddress();
    /// @notice Thrown when a write arrives while the registry is frozen.
    error RegistryFrozen();
    /// @notice Thrown when an empty value is submitted.
    error EmptyValue(bytes32 key);
    /// @notice Thrown when a key has no stored versions.
    error UnknownKey(bytes32 key);
    /// @notice Thrown when a version is zero or beyond the stored history.
    error UnknownVersion(bytes32 key, uint256 version);
    /// @notice Thrown when batch inputs differ in length.
    error LengthMismatch(uint256 keys, uint256 values);
    /// @notice Thrown when a batch is submitted with no entries.
    error EmptyBatch();

    /// @param admin_ Account that may freeze the registry.
    constructor(address admin_) {
        if (admin_ == address(0)) revert ZeroAddress();
        admin = admin_;
    }

    modifier onlyAdmin() {
        if (msg.sender != admin) revert NotAdmin(msg.sender);
        _;
    }

    modifier whenOpen() {
        if (frozen) revert RegistryFrozen();
        _;
    }

    /// @notice Stores `value` under `key` and returns the assigned version.
    /// @dev Versions are assigned sequentially per key and are never reused.
    function put(bytes32 key, string calldata value) external whenOpen returns (uint256 version) {
        version = _store(key, value);
    }

    /// @notice Stores a batch of values, reverting if any single entry is invalid.
    /// @param keys Record identifiers, one per value.
    /// @param values Values to append, in the same order as `keys`.
    /// @return versions Assigned version for each key, in input order.
    function putMany(bytes32[] calldata keys, string[] calldata values)
        external
        whenOpen
        returns (uint256[] memory versions)
    {
        if (keys.length != values.length) revert LengthMismatch(keys.length, values.length);
        if (keys.length == 0) revert EmptyBatch();
        versions = new uint256[](keys.length);
        for (uint256 i = 0; i < keys.length; i++) {
            versions[i] = _store(keys[i], values[i]);
        }
    }

    /// @notice Returns the value stored for `key` at `version`.
    function get(bytes32 key, uint256 version) external view returns (string memory value) {
        return _at(key, version).value;
    }

    /// @notice Returns the newest value for `key`.
    function latest(bytes32 key) external view returns (string memory value) {
        Version[] storage history = _history[key];
        if (history.length == 0) revert UnknownKey(key);
        return history[history.length - 1].value;
    }

    /// @notice Returns the newest version number for `key`, or zero when unknown.
    function latestVersion(bytes32 key) external view returns (uint256) {
        return _history[key].length;
    }

    /// @inheritdoc IVersionedRegistry
    function versionCount(bytes32 key) external view returns (uint256 count) {
        return _history[key].length;
    }

    /// @notice Returns the author and timestamp recorded for a specific version.
    function versionMeta(bytes32 key, uint256 version)
        external
        view
        returns (address author, uint64 storedAt)
    {
        Version storage entry = _at(key, version);
        return (entry.author, entry.storedAt);
    }

    /// @notice Returns true when at least one version exists for `key`.
    function knownKey(bytes32 key) external view returns (bool) {
        return _history[key].length > 0;
    }

    /// @notice Number of distinct keys that have been written at least once.
    function keyCount() external view returns (uint256) {
        return _keyCount;
    }

    /// @notice Blocks writes until `unfreeze` is called.
    function freeze() external onlyAdmin {
        frozen = true;
        emit FreezeChanged(true, msg.sender);
    }

    /// @notice Re-opens the registry for writes.
    function unfreeze() external onlyAdmin {
        frozen = false;
        emit FreezeChanged(false, msg.sender);
    }

    /// @dev Appends a version and emits the shared event.
    function _store(bytes32 key, string calldata value) private returns (uint256 version) {
        if (bytes(value).length == 0) revert EmptyValue(key);
        Version[] storage history = _history[key];
        if (history.length == 0) {
            _keyCount += 1;
        }
        history.push(
            Version({value: value, author: msg.sender, storedAt: uint64(block.timestamp)})
        );
        version = history.length;
        emit RecordPut(key, version, msg.sender);
    }

    /// @dev Resolves a 1-based version to its storage entry.
    function _at(bytes32 key, uint256 version) private view returns (Version storage entry) {
        Version[] storage history = _history[key];
        if (history.length == 0) revert UnknownKey(key);
        if (version == 0 || version > history.length) revert UnknownVersion(key, version);
        return history[version - 1];
    }
}
