// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/* Официальная библиотека Zama */
import { FHE, euint16 } from "@fhevm/solidity/lib/FHE.sol";
/* Конфиг сети (Sepolia) */
import { SepoliaConfig } from "@fhevm/solidity/config/ZamaConfig.sol";

/**
 * @title SimpleSecretSanta
 * @notice Минимальный приватный Secret Santa на FHEVM.
 *
 * Поток:
 *  1) Участники регистрируются с именем (имя — публично; индексы назначений — приватно).
 *  2) Организатор закрывает регистрацию и запускает draw():
 *     выбирается зашифрованный случайный сдвиг r∈[1..N-1], а получатель для i-го — (i+r) mod N.
 *     Все назначения сохраняются как euint16 и ACL даётся только соответствующему адресу.
 *  3) Участник вызывает getMyRecipientHandle() и расшифровывает через userDecrypt (EIP-712).
 *  4) Организатор может сделать все назначения публично дешифруемыми (перед вручением).
 *
 * Примечание: строки в FHE не поддерживаются, поэтому «имя получателя»
 * восстанавливается по расшифрованному индексу из публичного списка имён.
 */
contract SimpleSecretSanta is SepoliaConfig {
    /* ─── Ownable ─── */
    address public owner;
    modifier onlyOwner() { require(msg.sender == owner, "Not owner"); _; }
    constructor() { owner = msg.sender; }

    /* ─── События ─── */
    event Registered(address indexed user, string name, uint256 index);
    event RegistrationClosed(uint256 total);
    event DrawCompleted(uint256 total);
    event AssignmentHandle(address indexed giver, bytes32 handle);
    event AllAssignmentsPublic(uint256 total);

    /* ─── Модель участника ─── */
    struct Person { address addr; string name; }
    Person[] private _people;              // index -> (addr,name)
    mapping(address => uint256) private _idxByAddr;
    mapping(address => bool)    private _isReg;

    /* ─── Состояние ─── */
    bool public registrationOpen = true;
    bool public drawn;

    // Назначение для i-го: euint16 индекса получателя
    euint16[] private _assign;             // длина = N после draw()
    euint16   private _offsetEnc;          // зашифрованный сдвиг r (для аудита)

    /* ========== Регистрация ========== */

    function register(string calldata name) external {
        require(registrationOpen, "Registration closed");
        require(!_isReg[msg.sender], "Already registered");
        require(bytes(name).length > 0 && bytes(name).length <= 64, "Invalid name length");
        require(_people.length < type(uint16).max, "Too many participants"); // euint16 лимит

        uint256 idx = _people.length;
        _people.push(Person({ addr: msg.sender, name: name }));
        _idxByAddr[msg.sender] = idx;
        _isReg[msg.sender] = true;

        emit Registered(msg.sender, name, idx);
    }

    function closeRegistration() external onlyOwner {
        require(registrationOpen, "Already closed");
        require(_people.length >= 2, "Need at least 2 participants");
        registrationOpen = false;
        emit RegistrationClosed(_people.length);
    }

    /* ========== Распределение ========== */

    function draw() external onlyOwner {
        require(!registrationOpen, "Close registration first");
        require(!drawn, "Already drawn");
        uint256 n = _people.length;
        require(n >= 2, "Need at least 2 participants");
        require(n <= type(uint16).max, "Participants overflow");

        // r ∈ [1..n-1]
        euint16 r0 = FHE.randEuint16(uint16(n - 1));
        euint16 r  = FHE.add(r0, FHE.asEuint16(1));
        _offsetEnc = r;
        FHE.allowThis(_offsetEnc);

        _assign = new euint16[](n);
        euint16 Nenc = FHE.asEuint16(uint16(n));

        for (uint256 i = 0; i < n; i++) {
            // (i + r) mod n  (одно условное вычитание достаточно, т.к. i < n и r <= n-1)
            euint16 sum  = FHE.add(FHE.asEuint16(uint16(i)), r);
            euint16 recv = FHE.select(FHE.ge(sum, Nenc), FHE.sub(sum, Nenc), sum);

            _assign[i] = recv;

            // ACL: контракту — на дальнейшее использование, участнику — для userDecrypt
            FHE.allowThis(recv);
            FHE.allow(recv, _people[i].addr);

            emit AssignmentHandle(_people[i].addr, FHE.toBytes32(recv));
        }

        drawn = true;
        emit DrawCompleted(n);
    }

    /* ========== Публичное раскрытие по решению организатора ========== */

    function makeAllAssignmentsPublic() external onlyOwner {
        require(drawn, "Draw not done");
        uint256 n = _people.length;
        for (uint256 i = 0; i < n; i++) {
            FHE.makePubliclyDecryptable(_assign[i]);
        }
        emit AllAssignmentsPublic(n);
    }

    /* ========== Геттеры под фронт ========== */

    /// Версия контракта (для фронта)
    function version() external pure returns (string memory) {
        return "SimpleSecretSanta/1.0.0-sepolia";
    }

    /// Публичный список (для сопоставления индексов после дешифровки)
    function getParticipants()
        external
        view
        returns (address[] memory addrs, string[] memory names)
    {
        uint256 n = _people.length;
        addrs = new address[](n);
        names = new string[](n);
        for (uint256 i = 0; i < n; i++) {
            addrs[i] = _people[i].addr;
            names[i] = _people[i].name;
        }
    }

    /// Хэндл назначения для msg.sender (индекс получателя в массиве участников)
    function getMyRecipientHandle() external view returns (bytes32) {
        if (!drawn || !_isReg[msg.sender]) return bytes32(0);
        return FHE.toBytes32(_assign[_idxByAddr[msg.sender]]);
    }

    /// Быстрая проверка регистрации
    function isRegistered(address user) external view returns (bool) {
        return _isReg[user];
    }
}
