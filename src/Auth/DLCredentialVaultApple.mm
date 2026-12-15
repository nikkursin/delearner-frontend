#include "DLCredentialVault.h"

#import <Foundation/Foundation.h>
#import <Security/Security.h>

namespace {
NSData* keyTag(const QString& identifier)
{
    return [[@"com.delearner.app.session." stringByAppendingString:identifier.toNSString()]
            dataUsingEncoding:NSUTF8StringEncoding];
}

NSDictionary* keyQuery(const QString& identifier)
{
    return @{(__bridge NSString*)kSecClass: (__bridge NSString*)kSecClassKey,
             (__bridge NSString*)kSecAttrKeyType: (__bridge NSString*)kSecAttrKeyTypeECSECPrimeRandom,
             (__bridge NSString*)kSecAttrKeyClass: (__bridge NSString*)kSecAttrKeyClassPrivate,
             (__bridge NSString*)kSecAttrApplicationTag: keyTag(identifier)};
}

// Returned keys are retained by the caller.
SecKeyRef privateKey(const QString& identifier, bool create)
{
    NSMutableDictionary* query = [keyQuery(identifier) mutableCopy];
    query[(__bridge NSString*)kSecReturnRef] = @YES;
    CFTypeRef result = nullptr;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
    if (status == errSecSuccess)
        return (SecKeyRef)result;
    if (status != errSecItemNotFound || !create)
        return nullptr;

    NSMutableDictionary* attributes = [@{(__bridge NSString*)kSecAttrIsPermanent: @YES,
        (__bridge NSString*)kSecAttrApplicationTag: keyTag(identifier)} mutableCopy];
#if TARGET_OS_IPHONE
    attributes[(__bridge NSString*)kSecAttrAccessible] = (__bridge NSString*)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
#endif
    NSDictionary* parameters = @{(__bridge NSString*)kSecAttrKeyType: (__bridge NSString*)kSecAttrKeyTypeECSECPrimeRandom,
                                 (__bridge NSString*)kSecAttrKeySizeInBits: @256,
                                 (__bridge NSString*)kSecPrivateKeyAttrs: attributes};
    return SecKeyCreateRandomKey((__bridge CFDictionaryRef)parameters, nullptr);
}

NSURL* record(const QString& identifier, bool createDirectory)
{
    NSFileManager* files = NSFileManager.defaultManager;
    NSURL* support = [files URLForDirectory:NSApplicationSupportDirectory inDomain:NSUserDomainMask
                          appropriateForURL:nil create:createDirectory error:nil];
    NSURL* directory = [support URLByAppendingPathComponent:@"com.delearner.app/session-vault" isDirectory:YES];
    if (createDirectory && (![files createDirectoryAtURL:directory withIntermediateDirectories:YES
                                             attributes:@{NSFilePosixPermissions: @0700} error:nil]
            || ![directory setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil]))
        return nil;
    return [directory URLByAppendingPathComponent:identifier.toNSString()];
}

const SecKeyAlgorithm algorithm = kSecKeyAlgorithmECIESEncryptionCofactorVariableIVX963SHA256AESGCM;
}

bool DLCredentialVault::store(const QString& identifier, const QString& token)
{
    NSURL* url = record(identifier, true);
    if (!url)
        return false;
    SecKeyRef key = privateKey(identifier, true);
    if (!key)
        return false;
    SecKeyRef publicKey = SecKeyCopyPublicKey(key);
    CFRelease(key);
    if (!publicKey)
        return false;
    NSData* secret = [token.toNSString() dataUsingEncoding:NSUTF8StringEncoding];
    NSData* encrypted = CFBridgingRelease(SecKeyCreateEncryptedData(publicKey, algorithm,
        (__bridge CFDataRef)secret, nullptr));
    CFRelease(publicKey);
    return encrypted && [encrypted writeToURL:url options:NSDataWritingAtomic error:nil];
}

QString DLCredentialVault::read(const QString& identifier)
{
    NSURL* url = record(identifier, false);
    NSData* encrypted = url ? [NSData dataWithContentsOfURL:url] : nil;
    if (!encrypted)
        return {};
    SecKeyRef key = privateKey(identifier, false);
    if (!key)
        return {};
    NSData* secret = CFBridgingRelease(SecKeyCreateDecryptedData(key, algorithm,
        (__bridge CFDataRef)encrypted, nullptr));
    CFRelease(key);
    return secret ? QString::fromUtf8(static_cast<const char*>(secret.bytes), secret.length) : QString();
}

bool DLCredentialVault::remove(const QString& identifier)
{
    OSStatus status = SecItemDelete((__bridge CFDictionaryRef)keyQuery(identifier));
    if (status != errSecSuccess && status != errSecItemNotFound)
        return false;
    NSURL* url = record(identifier, false);
    if (!url)
        return false;
    NSError* error = nil;
    return [NSFileManager.defaultManager removeItemAtURL:url error:&error]
        || ([error.domain isEqualToString:NSCocoaErrorDomain] && error.code == NSFileNoSuchFileError);
}
