import XCTest
import BigInt
@testable import TonSwift

/// Values recorded with BigInt 5.3.0. A dependency or language mode update must not change them.
final class GoldenVectorsTests: XCTestCase {

    private let publicKey = Data(hex: "5754865e86d0ade1199301bbb0319a25ed6b129c4b0a57f28f62449b3df9c522")!
    private let secretKey = Data(hex: "34aebb9ea454967f16c407c0f8877763e86212116468169d93a3dcbcafe530c95754865e86d0ade1199301bbb0319a25ed6b129c4b0a57f28f62449b3df9c522")!
    private let mnemonicA = "cluster notice abandon frost gospel boring element situate click mix vague replace imitate garment useful crater resource dose tenant theme foam ancient phrase slight".components(separatedBy: " ")
    private let mnemonicB = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about".components(separatedBy: " ")
    private let big = "115792089237316195423570985008687907853269984665640564039457584007913129639935"

    // MARK: - Addresses

    func testAddresses() throws {
        let basechain = Address.mock(workchain: 0, seed: "golden")
        let masterchain = Address.mock(workchain: -1, seed: "golden")

        let actual = [
            basechain.toRaw(),
            basechain.toString(),
            basechain.toString(bounceable: false),
            basechain.toString(testOnly: true),
            basechain.toString(testOnly: true, bounceable: false),
            basechain.toString(urlSafe: false),
            masterchain.toRaw(),
            masterchain.toString(),
            try Builder().store(basechain).endCell().toString(),
            try Builder().store(masterchain).endCell().toString()
        ]
        XCTAssertEqual(actual, [
            "0:dd56de4137951d9c92681b03416ec15f886b4482a27e3a517d32f085244cbe5d",
            "EQDdVt5BN5UdnJJoGwNBbsFfiGtEgqJ-OlF9MvCFJEy-XXgi",
            "UQDdVt5BN5UdnJJoGwNBbsFfiGtEgqJ-OlF9MvCFJEy-XSXn",
            "kQDdVt5BN5UdnJJoGwNBbsFfiGtEgqJ-OlF9MvCFJEy-XcOo",
            "0QDdVt5BN5UdnJJoGwNBbsFfiGtEgqJ-OlF9MvCFJEy-XZ5t",
            "EQDdVt5BN5UdnJJoGwNBbsFfiGtEgqJ+OlF9MvCFJEy+XXgi",
            "-1:dd56de4137951d9c92681b03416ec15f886b4482a27e3a517d32f085244cbe5d",
            "Ef_dVt5BN5UdnJJoGwNBbsFfiGtEgqJ-OlF9MvCFJEy-XYdq",
            "x{801BAADBC826F2A3B3924D0360682DD82BF10D6890544FC74A2FA65E10A48997CBB_}",
            "x{9FFBAADBC826F2A3B3924D0360682DD82BF10D6890544FC74A2FA65E10A48997CBB_}"
        ])
        for string in actual.prefix(6) {
            XCTAssertEqual(try Address.parse(string), basechain)
        }
    }

    // MARK: - Cells

    func testBagOfCells() throws {
        let leaf = try Builder().store(uint: BigUInt(big)!, bits: 256).endCell()
        let middle = try Builder().store(uint: 5, bits: 3).store(int: -12345, bits: 33).store(ref: leaf).endCell()
        let chain = try Builder().store(uint: 0xdeadbeef, bits: 32).store(ref: middle).endCell()

        XCTAssertEqual([
            try chain.toBoc().hexString(),
            try chain.toBoc(idx: true, crc32: false).hexString(),
            chain.hash().hexString(),
            String(chain.depth())
        ], [
            "b5ee9c72410103010031000108deadbeef010109bffffcfc78020040ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffa312aafe",
            "b5ee9c728101030100310000070f0108deadbeef010109bffffcfc78020040ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
            "76e841d46a9d9ec80735520181a93b37a32e6a8a959b0ee937c82fab9e7a601b",
            "2"
        ])
        XCTAssertEqual(try Cell.fromBoc(src: chain.toBoc()), [chain])
    }

    /// `toBoc` does not keep a stable cell order for a tree with branches, so the hash is the recorded value.
    func testBagOfCellsWithBranches() throws {
        let root = try cellTree()
        let recorded = Data(hex: "b5ee9c7241010601005d000309deadbeefc00301020109bffffcfc78020040ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff0203cec005040037f680400000000000000000000000000000000000000000000000002000056420308c07cbb4")!

        XCTAssertEqual([root.hash().hexString(), String(root.depth())], [
            "3aed4d153e17032e6756118e65ba11677fbd574806e2647512d97027cfd6b447",
            "2"
        ])
        XCTAssertEqual(try Cell.fromBoc(src: recorded), [root])
        XCTAssertEqual(try Cell.fromBoc(src: root.toBoc()), [root])
        XCTAssertEqual(try Cell.fromBoc(src: root.toBoc(idx: true, crc32: false)), [root])
    }

    // MARK: - Wallets

    func testWalletSignatures() throws {
        let mainnet = WalletId(networkGlobalId: -239, workchain: 0)
        let testnet = WalletId(networkGlobalId: -3, workchain: 0, subwalletNumber: 1)
        let wallets: [WalletContract] = [
            try WalletV3(workchain: 0, publicKey: publicKey, revision: .r1),
            try WalletV3(workchain: 0, publicKey: publicKey, revision: .r2),
            WalletV4R1(publicKey: publicKey),
            WalletV4R2(publicKey: publicKey),
            WalletV5Beta(publicKey: publicKey, walletId: WalletIdBeta(networkGlobalId: -239, workchain: 0)),
            WalletV5R1(publicKey: publicKey, walletId: mainnet),
            WalletV5R1(publicKey: publicKey, walletId: testnet)
        ]
        let signer = WalletTransferSecretKeySigner(secretKey: secretKey)
        let args = try transferArgs()

        let actual = try wallets.flatMap { wallet -> [String] in
            let external = try wallet.createTransfer(args: args, messageType: .ext)
            let `internal` = try wallet.createTransfer(args: args, messageType: .int)
            return [
                try wallet.address().toRaw(),
                try external.signingMessage.endCell().hash().hexString(),
                try external.signMessage(signer: signer).hexString(),
                try `internal`.signMessage(signer: signer).hexString()
            ]
        }
        XCTAssertEqual(actual, [
            "0:49a7b8f9378d065c96c0a854a77d357501fe194f21c832945b29cb9d3615896d",
            "92fb18572ee59ebbae5704a7a138a924fcfd566cda9d024d8b27e656316715ee",
            "464ed71d053ec8988f2d7d2aa92724b924a0ab4078db0eee54ccd980ae016144b60918ce396c8bfba1099270348646af3fff693c9ef2ca9e5985fcfd74bce507",
            "464ed71d053ec8988f2d7d2aa92724b924a0ab4078db0eee54ccd980ae016144b60918ce396c8bfba1099270348646af3fff693c9ef2ca9e5985fcfd74bce507",
            "0:340ffe5676eb1a081f92a67a04ea5e53cdd06680e9334dc5eb761d29c7a837cc",
            "92fb18572ee59ebbae5704a7a138a924fcfd566cda9d024d8b27e656316715ee",
            "464ed71d053ec8988f2d7d2aa92724b924a0ab4078db0eee54ccd980ae016144b60918ce396c8bfba1099270348646af3fff693c9ef2ca9e5985fcfd74bce507",
            "464ed71d053ec8988f2d7d2aa92724b924a0ab4078db0eee54ccd980ae016144b60918ce396c8bfba1099270348646af3fff693c9ef2ca9e5985fcfd74bce507",
            "0:229a13f039873967524ffe975dc68f364873a5ebb4f42e4970f75a4ab525f643",
            "218361e59a24aee4907e5e247643437fe7d52f4f3d7b34b043009cb95c1b9304",
            "48e48e503745397b85d39d3aa2c46d370d8683648f1a1cdddb8424cafce35442fd4b229c359f7963f5620fa79101b9af7bad94b87168092c731ac8f250223907",
            "48e48e503745397b85d39d3aa2c46d370d8683648f1a1cdddb8424cafce35442fd4b229c359f7963f5620fa79101b9af7bad94b87168092c731ac8f250223907",
            "0:e7045e094c52874d88ee94427235de1db2d2c61f59b9d54acb76ed35fedc38cf",
            "218361e59a24aee4907e5e247643437fe7d52f4f3d7b34b043009cb95c1b9304",
            "48e48e503745397b85d39d3aa2c46d370d8683648f1a1cdddb8424cafce35442fd4b229c359f7963f5620fa79101b9af7bad94b87168092c731ac8f250223907",
            "48e48e503745397b85d39d3aa2c46d370d8683648f1a1cdddb8424cafce35442fd4b229c359f7963f5620fa79101b9af7bad94b87168092c731ac8f250223907",
            "0:918b1e38d27a6cbc353cf11119f2e509e2379d3c4897fd0942822f79e2785952",
            "97de60e327518a2d2aef485e48a5384b7d6cafb97858cbd89ec776252a51db28",
            "e9db67c159436649f1ccb1c11a047c57dd5b00c5e8817693b66b4c9b9d6375ca0fed25a49f1ba5f7f70253b379b035f074d846009cec34b80857238fab6ab50c",
            "53cc89c269dc5551591cc6c6ad26044b0eedc51008decebe0963415b402e13c9d66027cb5fe38163ac81c529a3674f8ea069933340734ce9a829542b92a66a05",
            "0:6251bc23a01e7a6fb098b6888f9d8e6f3e1d85c23bdaea310f061aa7b6d8d02a",
            "a29b9cc3c8ebf45f1d506d3e628e5501878814658558812752e00de0fc4c15ec",
            "d771016d8043e659b15a91fc3154f22187429be41ae30ff8ee9a23c0506393f4662a110af4d67fa9be005c8e56aed3f2df85e5b6865d1b563a991e1764b79e0c",
            "b6d705222b48bb22969188cdcff50328699825bf6bf6450d936fc20842546349db9a3d1d7c796ef7c40700cda3d998a28f3b3e9aefcc7ac87ea0565305e59801",
            "0:c7bba1f15a6fe673850efe58ac22190fd5a5ed0c02956e6dae51feab6180626e",
            "ffca4fb80b93236739ce5566b2cd38732046fc0cfacd60420c5b0336fff70b77",
            "85bcc3b8de7f28a5696c4a5cf2bafb3c052c442dcdc768f103181f1cc79fa1cf2bc49909e67a2c6802eb76aaa90eb1d343149a2d47ffe6a87bdc943dfa4e3d03",
            "f7ea697cf09a41e2739869454b70da060a35f5ef5b3e9ff72a66358cb5cfc931c5cae1f4bd1a21e575bc002edb9c3d0d7a9d2b3b3f95bfc9fdc362034aa02c0a"
        ])
    }

    // MARK: - Mnemonic

    func testMnemonicToKeys() throws {
        let ton = try Mnemonic.mnemonicToPrivateKey(mnemonicArray: mnemonicA)
        let bip39 = try Mnemonic.bip39MnemonicToPrivateKey(mnemonicArray: mnemonicB)

        XCTAssertEqual([
            ton.publicKey.hexString,
            ton.privateKey.hexString,
            bip39.publicKey.hexString,
            bip39.privateKey.hexString,
            Mnemonic.bip39MnemonicToSeed(mnemonicArray: mnemonicB).hexString()
        ], [
            "34eb4b67d64f74d989ce2bc2e3dfddb7ed4cb0eec92f29fbecd05b1eabab0254",
            "c893fc0b676782a5c157ad8fddb389f75caba6eea1c198d8075a8a43afce70a934eb4b67d64f74d989ce2bc2e3dfddb7ed4cb0eec92f29fbecd05b1eabab0254",
            "7952e94118f34607c75e23258dd9220d66ccac5a3ee074125c25068e8107bfbf",
            "b477ef5ed17fb8a2b8faddd7a9835a227243a82c70b190c7af4896155aa7df9f7952e94118f34607c75e23258dd9220d66ccac5a3ee074125c25068e8107bfbf",
            "5eb00bbddcf069084889a8ab9155568165f5c453ccb85e70811aaed6f6da5fc19a5ac40b389cd370d086206dec8aa6c43daea6690f20ad3d8d48b2d2ce9e38e4"
        ])
    }

    // MARK: - Comment encryption

    /// The prefix of an encrypted comment is random, so the recorded value is a cipher text to decrypt.
    func testCommentDecryption() throws {
        let sender = try Mnemonic.mnemonicToPrivateKey(mnemonicArray: mnemonicA)
        let recipient = try Mnemonic.bip39MnemonicToPrivateKey(mnemonicArray: mnemonicB)
        let senderAddress = Address.mock(workchain: 0, seed: "golden")
        let comment = "golden comment: привет 💎"

        func decrypt(_ cipherText: String) throws -> String? {
            try CommentDecryptor(
                privateKey: recipient.privateKey,
                publicKey: recipient.publicKey,
                cipherText: cipherText,
                senderAddress: senderAddress
            ).decrypt()
        }

        let encrypted = try CommentEncryptor(
            comment: comment,
            senderPublicKey: sender.publicKey,
            senderPrivateKey: sender.privateKey,
            peerPublicKey: recipient.publicKey,
            senderAddress: senderAddress
        ).encrypt()
        XCTAssertEqual(try decrypt(encrypted.hexString()), comment)

        let recorded = "4db9a226cebc32de4e9008e76e06ffba8b801cb4f7cf5de9b0f55d902aacbdeb92a17f242b2d6345bf26ed1973b60d0657e8ef28af869a972715f739ada792e1ed9603b0c326f2b59450f42362d8a56a3c18c9d956aa937c9261d97b0b0210460793696e67fe6e7cf45d51bf75181cd2"
        XCTAssertEqual(try decrypt(recorded), comment, encrypted.hexString())
        XCTAssertEqual(
            try EncryptedCommentCellBuilder.buildCell(encryptedData: Data(hex: recorded)!).hash().hexString(),
            "33b5d5ac26535d51bcd4a739ded5cbf19fe3e05c0bf9f96b653bab8f12c70a7e"
        )
    }

    // MARK: - Jetton

    func testJettonTransferBody() throws {
        let transfer = JettonTransferData(
            queryId: 543,
            amount: BigUInt("1234567890123456789012345678901234"),
            toAddress: Address.mock(workchain: 0, seed: "to"),
            responseAddress: Address.mock(workchain: -1, seed: "response"),
            forwardAmount: BigUInt(1),
            forwardPayload: try Builder().store(int: 0, bits: 32).writeSnakeData(Data("golden".utf8)).endCell(),
            customPayload: try cellTree()
        )
        let body = try Builder().store(transfer).endCell()

        XCTAssertEqual([
            try body.toString(),
            body.hash().hexString()
        ], [
            "x{0F8A7EA5000000000000021FE3CDE6FFF9732DE825CD07E96AFF2800CC7D437FFFCA071E7E19ECCFE29884AFDFEA5AEF9CFE54431EE5D250CC2DD4733FEA7D2CF48A948FF6B690721705D5096F3456CCAD3343D53650CEB3354B5C65686203}\n x{DEADBEEFC_}\n  x{CEC_}\n   x{64203_}\n   x{F680400000000000000000000000000000000000000000000000002_}\n  x{BFFFFCFC7}\n   x{FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF}\n  x{FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF}\n x{00000000676F6C64656E}",
            "fb98f5fab38deecf646fa991b393a574d58952871af746083835d827695a9521"
        ])
        let decoded: JettonTransferData = try body.beginParse().loadType()
        XCTAssertEqual(decoded.amount, transfer.amount)
    }

    // MARK: - Big integers

    func testBigIntegerParsing() {
        XCTAssertEqual(BigUInt(big), (BigUInt(1) << 256) - 1)
        XCTAssertEqual(BigUInt(String(repeating: "f", count: 64), radix: 16), BigUInt(big))
        XCTAssertEqual(BigUInt(String(repeating: "F", count: 64), radix: 16), BigUInt(big))
        XCTAssertEqual(BigInt("-" + big), -BigInt(big)!)
        XCTAssertEqual(BigInt("+42"), 42)
        XCTAssertEqual(BigUInt("000123"), 123)
        XCTAssertEqual(BigUInt(stringLiteral: "100000000"), 100_000_000)
        XCTAssertEqual(String(BigUInt(big)!), big)
        XCTAssertEqual(String(BigInt("-" + big)!), "-" + big)
        XCTAssertEqual(String(BigUInt(big)!, radix: 16), String(repeating: "f", count: 64))
        XCTAssertEqual(BigUInt("18446744073709551616"), BigUInt(1) << 64)

        // "", "-", "+" and "-0" are not here: BigInt 5.4 and later parse them as nil, nil, nil and 0, BigInt 5.3 as 0, -0, 0 and -0.
        let edgeCases = ["+1", "-1", " 1", "1 ", "1_000", "0x10", "1.5", "1e3", "abc", "١"]
        XCTAssertEqual(edgeCases.map { "\($0)|\(describe(BigUInt($0)))|\(describe(BigInt($0)))" }, [
            "+1|1|1",
            "-1|nil|-1",
            " 1|nil|nil",
            "1 |nil|nil",
            "1_000|nil|nil",
            "0x10|nil|nil",
            "1.5|nil|nil",
            "1e3|nil|nil",
            "abc|nil|nil",
            "١|nil|nil"
        ])
    }

    func testBigIntegerDivision() {
        let dividends = [BigInt(big)!, BigInt("-" + big)!, BigInt(7), BigInt(-7), BigInt(0), BigInt(1) << 128]
        let divisors = [BigInt(1), BigInt(-2), BigInt(1_000_000_000), BigInt(UInt64.max), (BigInt(1) << 127) + 12345, -(BigInt(1) << 200)]

        XCTAssertEqual(dividends.map { dividend in
            divisors.map { divisor in
                let (quotient, remainder) = dividend.quotientAndRemainder(dividingBy: divisor)
                XCTAssertEqual(quotient * divisor + remainder, dividend)
                return "\(quotient),\(remainder),\(dividend.modulus(divisor))"
            }.joined(separator: ";")
        }, [
            "115792089237316195423570985008687907853269984665640564039457584007913129639935,0,0;-57896044618658097711785492504343953926634992332820282019728792003956564819967,1,1;115792089237316195423570985008687907853269984665640564039457584007913,129639935,129639935;6277101735386680764176071790128604879584176795969512275969,0,0;680564733841876926926749214863536373532,609596099,609596099;-72057594037927935,1606938044258990275541962092341162602522202993782792835301375,1606938044258990275541962092341162602522202993782792835301375",
            "-115792089237316195423570985008687907853269984665640564039457584007913129639935,0,0;57896044618658097711785492504343953926634992332820282019728792003956564819967,-1,1;-115792089237316195423570985008687907853269984665640564039457584007913,-129639935,870360065;-6277101735386680764176071790128604879584176795969512275969,0,0;-680564733841876926926749214863536373532,-609596099,170141183460469231731687303715274521974;72057594037927935,-1606938044258990275541962092341162602522202993782792835301375,1",
            "7,0,0;-3,1,1;0,7,7;0,7,7;0,7,7;0,7,7",
            "-7,0,0;3,-1,1;0,-7,999999993;0,-7,18446744073709551608;0,-7,170141183460469231731687303715884118066;0,-7,1606938044258990275541962092341162602522202993782792835301369",
            "0,0,0;0,0,0;0,0,0;0,0,0;0,0,0;0,0,0",
            "340282366920938463463374607431768211456,0,0;-170141183460469231731687303715884105728,0,0;340282366920938463463374607431,768211456,768211456;18446744073709551617,1,1;1,170141183460469231731687303715884093383,170141183460469231731687303715884093383;0,340282366920938463463374607431768211456,340282366920938463463374607431768211456"
        ])
    }

    func testBigIntegerSerialization() {
        let values = [BigInt(0), 1, -1, 127, 128, -128, -129, 255, 256, BigInt(UInt64.max), BigInt(1) << 64, BigInt(big)!, BigInt("-" + big)!]

        XCTAssertEqual(values.map { value in
            let signed = value.serialize()
            let unsigned = value.magnitude.serialize()
            XCTAssertEqual(BigInt(signed), value)
            XCTAssertEqual(BigUInt(unsigned), value.magnitude)
            return "\(signed.hexString())|\(unsigned.hexString())|\(value.bitWidth)|\(value.magnitude.bitWidth)"
        }, [
            "||0|0",
            "0001|01|2|1",
            "0101|01|2|1",
            "007f|7f|8|7",
            "0080|80|9|8",
            "0180|80|9|8",
            "0181|81|9|8",
            "00ff|ff|9|8",
            "000100|0100|10|9",
            "00ffffffffffffffff|ffffffffffffffff|65|64",
            "00010000000000000000|010000000000000000|66|65",
            "00ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff|ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff|257|256",
            "01ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff|ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff|257|256"
        ])
    }

    func testBigIntegerCodable() throws {
        let unsigned = [BigUInt(0), 1, BigUInt(UInt64.max), BigUInt(1) << 64, BigUInt(big)!]
        let signed = [BigInt(0), 1, -1, BigInt(Int64.min), BigInt("-" + big)!]
        let recordedUnsigned = #"[["+",0],["+",1],["+",18446744073709551615],["+",1,0],["+",18446744073709551615,18446744073709551615,18446744073709551615,18446744073709551615]]"#
        let recordedSigned = #"[["+",0],["+",1],["-",1],["-",9223372036854775808],["-",18446744073709551615,18446744073709551615,18446744073709551615,18446744073709551615]]"#

        XCTAssertEqual(String(decoding: try JSONEncoder().encode(unsigned), as: UTF8.self), recordedUnsigned)
        XCTAssertEqual(String(decoding: try JSONEncoder().encode(signed), as: UTF8.self), recordedSigned)
        XCTAssertEqual(try JSONDecoder().decode([BigUInt].self, from: Data(recordedUnsigned.utf8)), unsigned)
        XCTAssertEqual(try JSONDecoder().decode([BigInt].self, from: Data(recordedSigned.utf8)), signed)
    }

    func testVarUIntEdges() throws {
        let max120 = (BigUInt(1) << 120) - 1
        let max248 = (BigUInt(1) << 248) - 1

        XCTAssertEqual(try [BigUInt(0), 1, 255, 256, BigUInt(UInt64.max), BigUInt(1) << 64, max120].map {
            try Builder().store(VarUInt120(value: $0)).endCell().toString()
        }, [
            "x{0}",
            "x{101}",
            "x{1FF}",
            "x{20100}",
            "x{8FFFFFFFFFFFFFFFF}",
            "x{9010000000000000000}",
            "x{FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF}"
        ])
        XCTAssertEqual(try [BigUInt(0), 1, 255, 256, max120, max248].map {
            try Builder().store(VarUInt248(value: $0)).endCell().toString()
        }, [
            "x{04_}",
            "x{080C_}",
            "x{0FFC_}",
            "x{100804_}",
            "x{7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFC_}",
            "x{FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFC_}"
        ])
        for value in [BigUInt(0), 1, 256, max120] {
            let decoded: VarUInt120 = try Builder().store(VarUInt120(value: value)).endCell().beginParse().loadType()
            XCTAssertEqual(decoded.value, value)
        }
        for value in [BigUInt(0), 1, 256, max248] {
            let decoded: VarUInt248 = try Builder().store(VarUInt248(value: value)).endCell().beginParse().loadType()
            XCTAssertEqual(decoded.value, value)
        }
        XCTAssertThrowsError(try Builder().store(VarUInt120(value: max120 + 1))) {
            XCTAssertEqual($0 as? TonError, .varUIntOutOfBounds(limit: 16, actualBits: 121))
        }
        XCTAssertThrowsError(try Builder().store(VarUInt248(value: max248 + 1))) {
            XCTAssertEqual($0 as? TonError, .varUIntOutOfBounds(limit: 32, actualBits: 249))
        }
    }

    // MARK: - Helpers

    private func cellTree() throws -> Cell {
        let leaf = try Builder().store(uint: BigUInt(big)!, bits: 256).endCell()
        let unaligned = try Builder().store(uint: 5, bits: 3).store(int: -12345, bits: 33).store(ref: leaf).endCell()
        let libraries: [UInt32: VarUInt248] = [1: VarUInt248(value: 1), 7: VarUInt248(value: BigUInt(1) << 200)]
        return try Builder()
            .store(uint: 0xdeadbeef, bits: 32)
            .store(libraries)
            .store(ref: unaligned)
            .store(ref: leaf)
            .endCell()
    }

    private func transferArgs() throws -> WalletTransferData {
        WalletTransferData(
            seqno: 62,
            messages: [
                try .internal(
                    to: Address.mock(workchain: 0, seed: "recipient"),
                    value: BigUInt("123456789012345678901"),
                    textPayload: ""
                ),
                .internal(
                    to: Address.mock(workchain: -1, seed: "recipient"),
                    value: BigUInt(1),
                    bounce: false,
                    body: try cellTree()
                )
            ],
            sendMode: .walletDefault(),
            timeout: 1680179023
        )
    }

    private func describe<T>(_ value: T?) -> String {
        value.map { "\($0)" } ?? "nil"
    }
}
