// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC721Receiver {
    function onERC721Received(address operator, address from, uint256 tokenId, bytes calldata data)
        external
        returns (bytes4);
}

/// @title Firefly Jar
/// @notice The item players claim in the Firefly Jar demo: an ERC-721 token with its picture on-chain.
/// @dev DEMO ONLY, made for Beam Testnet, and not audited. Anyone can mint as many jars as they like,
/// so a jar proves nothing about a score. A real game must limit who can mint, for example by checking
/// a signature from its own server, and should build on an audited library such as OpenZeppelin.
contract FireflyJar {
    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);
    event Approval(address indexed owner, address indexed approved, uint256 indexed tokenId);
    event ApprovalForAll(address indexed owner, address indexed operator, bool approved);

    error InvalidAddress();
    error InvalidAmount();
    error NotAllowed();
    error UnknownToken();
    error WrongOwner();
    error UnsafeReceiver();

    string public constant name = "Firefly Jar";
    string public constant symbol = "JAR";
    uint256 public constant MAX_PER_MINT = 10;

    /// @notice How many jars exist. They are numbered from 1.
    uint256 public totalSupply;

    mapping(uint256 tokenId => address) private _owners;
    mapping(address owner => uint256) private _balances;
    mapping(uint256 tokenId => address) private _approvals;
    mapping(address owner => mapping(address operator => bool)) public isApprovedForAll;

    // The name, description and picture, as Base64 JSON. Every jar looks the same.
    string private constant _METADATA =
        "data:application/json;base64,eyJuYW1lIjoiRmlyZWZseSBKYXIiLCJkZXNjcmlwdGlvbiI6IldvbiBieSBzY29yaW5"
        "nIDEwIHBvaW50cyBpbiBGaXJlZmx5IEphciwgdGhlIG9wZW4tc291cmNlIGRlbW8gb2YgdGhlIEJlYW0gU0RLIGZvciBHb2R"
        "vdC4iLCJpbWFnZSI6ImRhdGE6aW1hZ2Uvc3ZnK3htbDtiYXNlNjQsUEhOMlp5QjRiV3h1Y3owaWFIUjBjRG92TDNkM2R5NTN"
        "NeTV2Y21jdk1qQXdNQzl6ZG1jaUlIWnBaWGRDYjNnOUlqQWdNQ0F4TURBZ01UQXdJajQ4Y21WamRDQjNhV1IwYUQwaU1UQXd"
        "JaUJvWldsbmFIUTlJakV3TUNJZ1ptbHNiRDBpSXpFd01XTXpZU0l2UGp4eVpXTjBJSGc5SWpJNElpQjVQU0l6TUNJZ2QybGt"
        "kR2c5SWpRMElpQm9aV2xuYUhROUlqVTBJaUJ5ZUQwaU1URWlJR1pwYkd3OUlpTXlZalUyTmpBaUlITjBjbTlyWlQwaUkyTm1"
        "aVGhsTkNJZ2MzUnliMnRsTFhkcFpIUm9QU0l5SWk4K1BISmxZM1FnZUQwaU16TWlJSGs5SWpFNUlpQjNhV1IwYUQwaU16UWl"
        "JR2hsYVdkb2REMGlNVEVpSUhKNFBTSXpJaUJtYVd4c1BTSWpZems0WVROaklpOCtQR2NnWm1sc2JEMGlJMlptWXpnMU55SSt"
        "QR05wY21Oc1pTQmplRDBpTlRBaUlHTjVQU0kyTUNJZ2NqMGlNVFlpSUc5d1lXTnBkSGs5SWk0eU5TSXZQanhqYVhKamJHVWd"
        "ZM2c5SWpVd0lpQmplVDBpTmpBaUlISTlJallpTHo0OFkybHlZMnhsSUdONFBTSXpPU0lnWTNrOUlqUTJJaUJ5UFNJeklpOCt"
        "QR05wY21Oc1pTQmplRDBpTmpFaUlHTjVQU0kwTkNJZ2NqMGlNeUl2UGp4amFYSmpiR1VnWTNnOUlqWXdJaUJqZVQwaU56VWl"
        "JSEk5SWpNaUx6NDhMMmMrUEM5emRtYysifQ==";

    /// @notice Creates new jars for a player. The demo calls mint(playerWallet, 1).
    function mint(address to, uint256 amount) external {
        if (to == address(0)) revert InvalidAddress();
        if (amount == 0 || amount > MAX_PER_MINT) revert InvalidAmount();
        uint256 tokenId = totalSupply;
        totalSupply = tokenId + amount;
        _balances[to] += amount;
        for (uint256 i = 0; i < amount; i++) {
            tokenId++;
            _owners[tokenId] = to;
            emit Transfer(address(0), to, tokenId);
        }
    }

    function tokenURI(uint256 tokenId) external view returns (string memory) {
        ownerOf(tokenId); // Reverts if the jar does not exist.
        return _METADATA;
    }

    function ownerOf(uint256 tokenId) public view returns (address owner) {
        owner = _owners[tokenId];
        if (owner == address(0)) revert UnknownToken();
    }

    function balanceOf(address owner) external view returns (uint256) {
        if (owner == address(0)) revert InvalidAddress();
        return _balances[owner];
    }

    function getApproved(uint256 tokenId) external view returns (address) {
        ownerOf(tokenId);
        return _approvals[tokenId];
    }

    function approve(address approved, uint256 tokenId) external {
        address owner = ownerOf(tokenId);
        if (msg.sender != owner && !isApprovedForAll[owner][msg.sender]) revert NotAllowed();
        _approvals[tokenId] = approved;
        emit Approval(owner, approved, tokenId);
    }

    function setApprovalForAll(address operator, bool approved) external {
        if (operator == address(0)) revert InvalidAddress();
        isApprovedForAll[msg.sender][operator] = approved;
        emit ApprovalForAll(msg.sender, operator, approved);
    }

    function transferFrom(address from, address to, uint256 tokenId) public {
        address owner = ownerOf(tokenId);
        if (owner != from) revert WrongOwner();
        if (to == address(0)) revert InvalidAddress();
        if (msg.sender != owner && !isApprovedForAll[owner][msg.sender] && msg.sender != _approvals[tokenId]) {
            revert NotAllowed();
        }
        delete _approvals[tokenId];
        _balances[from]--;
        _balances[to]++;
        _owners[tokenId] = to;
        emit Transfer(from, to, tokenId);
    }

    function safeTransferFrom(address from, address to, uint256 tokenId) external {
        safeTransferFrom(from, to, tokenId, "");
    }

    function safeTransferFrom(address from, address to, uint256 tokenId, bytes memory data) public {
        transferFrom(from, to, tokenId);
        if (to.code.length == 0) return;
        bytes4 answer = IERC721Receiver(to).onERC721Received(msg.sender, from, tokenId, data);
        if (answer != IERC721Receiver.onERC721Received.selector) revert UnsafeReceiver();
    }

    function supportsInterface(bytes4 id) external pure returns (bool) {
        // ERC-165, ERC-721 and ERC-721 Metadata.
        return id == 0x01ffc9a7 || id == 0x80ac58cd || id == 0x5b5e139f;
    }
}
