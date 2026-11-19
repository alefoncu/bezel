import CommonCrypto
import CryptoKit
import Foundation

enum BackupVaultError: LocalizedError, Equatable {
    case notEncrypted
    case wrongPassphraseOrDamaged
    case weakPassphrase
    case keyDerivationFailed

    var errorDescription: String? {
        switch self {
        case .notEncrypted: loc("This backup isn't encrypted.")
        case .wrongPassphraseOrDamaged: loc("The passphrase is wrong, or the file is damaged.")
        case .weakPassphrase: loc("Use a passphrase of at least 8 characters.")
        case .keyDerivationFailed: loc("The passphrase couldn't be processed.")
        }
    }
}

/// Passphrase-protected backups. The file is `magic | salt | iterations | AES-256-GCM(JSON)`.
/// The key comes from the passphrase with PBKDF2-HMAC-SHA256; nothing is stored but the salt and cost.
/// There is no recovery: a lost passphrase means a lost backup, which is the point.
enum BackupVault {
    static let magic = Data("BEZELENC1".utf8)
    static let saltLength = 16
    static let defaultIterations: UInt32 = 600_000
    static let minimumPassphraseLength = 8

    static func isEncrypted(_ data: Data) -> Bool {
        data.starts(with: magic)
    }

    static func seal(_ plaintext: Data, passphrase: String, iterations: UInt32 = defaultIterations) throws -> Data {
        guard passphrase.count >= minimumPassphraseLength else { throw BackupVaultError.weakPassphrase }
        var salt = Data(count: saltLength)
        let status = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, saltLength, $0.baseAddress!) }
        guard status == errSecSuccess else { throw BackupVaultError.keyDerivationFailed }

        let key = try deriveKey(passphrase: passphrase, salt: salt, iterations: iterations)
        let box = try AES.GCM.seal(plaintext, using: key, authenticating: header(salt: salt, iterations: iterations))
        guard let combined = box.combined else { throw BackupVaultError.keyDerivationFailed }
        return header(salt: salt, iterations: iterations) + combined
    }

    static func open(_ data: Data, passphrase: String) throws -> Data {
        guard isEncrypted(data) else { throw BackupVaultError.notEncrypted }
        let headerLength = magic.count + saltLength + 4
        guard data.count > headerLength else { throw BackupVaultError.wrongPassphraseOrDamaged }

        let saltStart = data.startIndex + magic.count
        let salt = data[saltStart..<saltStart + saltLength]
        let iterations = data[(saltStart + saltLength)..<(saltStart + saltLength + 4)]
            .reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        guard iterations >= 1000, iterations <= 10_000_000 else { throw BackupVaultError.wrongPassphraseOrDamaged }

        let key = try deriveKey(passphrase: passphrase, salt: Data(salt), iterations: iterations)
        do {
            let box = try AES.GCM.SealedBox(combined: data[(data.startIndex + headerLength)...])
            return try AES.GCM.open(box, using: key, authenticating: Data(data[data.startIndex..<data.startIndex + headerLength]))
        } catch {
            throw BackupVaultError.wrongPassphraseOrDamaged
        }
    }

    private static func header(salt: Data, iterations: UInt32) -> Data {
        var data = magic + salt
        for shift in stride(from: 24, through: 0, by: -8) { data.append(UInt8((iterations >> UInt32(shift)) & 0xFF)) }
        return data
    }

    private static func deriveKey(passphrase: String, salt: Data, iterations: UInt32) throws -> SymmetricKey {
        var derived = [UInt8](repeating: 0, count: 32)
        let password = Array(passphrase.precomposedStringWithCanonicalMapping.utf8)
        let status = salt.withUnsafeBytes { saltBytes in
            CCKeyDerivationPBKDF(
                CCPBKDFAlgorithm(kCCPBKDF2),
                password.map { Int8(bitPattern: $0) }, password.count,
                saltBytes.bindMemory(to: UInt8.self).baseAddress!, salt.count,
                CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), iterations,
                &derived, derived.count
            )
        }
        guard status == kCCSuccess else { throw BackupVaultError.keyDerivationFailed }
        return SymmetricKey(data: derived)
    }
}

/// What a backup file holds, read back from the file itself so the user can check it before trusting it.
struct BackupManifest: Equatable {
    var exportedAt: Date
    var watches: Int
    var valuations: Int
    var timingMeasurements: Int
    var serviceRecords: Int
    var documents: Int
    var wearDays: Int

    init(_ backup: CollectionBackup) {
        exportedAt = backup.exportedAt
        watches = backup.watches.count
        valuations = backup.watches.reduce(0) { $0 + $1.pricePoints.count }
        timingMeasurements = backup.watches.reduce(0) { $0 + $1.timingSessions.reduce(0) { $0 + $1.measurements.count } }
        serviceRecords = backup.watches.reduce(0) { $0 + $1.serviceRecords.count }
        documents = backup.watches.reduce(0) { $0 + $1.documents.count }
        wearDays = backup.watches.reduce(0) { $0 + $1.wearLogs.count }
    }

    var summary: String {
        String(format: loc("%lld watches, %lld valuations, %lld timing measurements, %lld service records, %lld document entries and %lld wear days."),
               watches, valuations, timingMeasurements, serviceRecords, documents, wearDays)
    }
}

enum BackupVerifier {
    /// Reads a backup (encrypted or not) and returns what it contains. Throws if it can't be read back.
    @MainActor
    static func manifest(of data: Data, passphrase: String?) throws -> (backup: CollectionBackup, manifest: BackupManifest) {
        let plain = BackupVault.isEncrypted(data) ? try BackupVault.open(data, passphrase: passphrase ?? "") : data
        let backup = try CollectionRestore.load(plain)
        return (backup, BackupManifest(backup))
    }
}
