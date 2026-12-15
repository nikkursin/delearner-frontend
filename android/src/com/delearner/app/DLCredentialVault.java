package com.delearner.app;

import android.content.Context;
import android.util.AtomicFile;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;

import java.io.File;
import java.io.FileOutputStream;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

public final class DLCredentialVault {
    private static String alias(String id) { return "com.delearner.app.session." + id; }

    private static File file(Context context, String id) {
        return new File(context.getNoBackupFilesDir(), alias(id));
    }

    private static KeyStore keys() throws Exception {
        KeyStore keys = KeyStore.getInstance("AndroidKeyStore");
        keys.load(null);
        return keys;
    }

    public static boolean store(Context context, String id, String token) {
        try {
            SecretKey key = (SecretKey)keys().getKey(alias(id), null);
            if (key == null) {
                KeyGenerator generator = KeyGenerator.getInstance("AES", "AndroidKeyStore");
                generator.init(new KeyGenParameterSpec.Builder(alias(id),
                        KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                        .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                        .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
                key = generator.generateKey();
            }
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE, key);
            byte[] encrypted = cipher.doFinal(token.getBytes(StandardCharsets.UTF_8));
            byte[] iv = cipher.getIV();
            AtomicFile record = new AtomicFile(file(context, id));
            FileOutputStream stream = record.startWrite();
            try {
                stream.write(ByteBuffer.allocate(1 + iv.length + encrypted.length)
                        .put((byte)iv.length).put(iv).put(encrypted).array());
                record.finishWrite(stream);
            } catch (Exception failure) {
                record.failWrite(stream);
                throw failure;
            }
            return true;
        } catch (Exception failure) {
            return false;
        }
    }

    public static String read(Context context, String id) {
        try {
            SecretKey key = (SecretKey)keys().getKey(alias(id), null);
            ByteBuffer data = ByteBuffer.wrap(new AtomicFile(file(context, id)).readFully());
            byte[] iv = new byte[Byte.toUnsignedInt(data.get())];
            data.get(iv);
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.DECRYPT_MODE, key, new GCMParameterSpec(128, iv));
            byte[] encrypted = new byte[data.remaining()];
            data.get(encrypted);
            return new String(cipher.doFinal(encrypted), StandardCharsets.UTF_8);
        } catch (Exception failure) {
            return null;
        }
    }

    public static boolean remove(Context context, String id) {
        try {
            keys().deleteEntry(alias(id));
            new AtomicFile(file(context, id)).delete();
            return true;
        } catch (Exception failure) {
            return false;
        }
    }
}
