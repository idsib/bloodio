package dev.bloodnative.tour;

import android.content.SharedPreferences;
import android.security.keystore.*;
import android.util.Base64;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import java.util.concurrent.*;
import javax.crypto.*;
import javax.crypto.spec.GCMParameterSpec;

// A single ordered worker survives activity recreation. Never log saved state or manifest paths.
final class PreferencesStore {
    private static final String ALIAS="bloodio.local.v1";
    private static final String PREFIX="sealed1.";
    static final ExecutorService worker=new ThreadPoolExecutor(0,1,10,TimeUnit.SECONDS,new LinkedBlockingQueue<>());
    private final SharedPreferences store;
    private boolean locked;

    PreferencesStore(SharedPreferences store){this.store=store;}

    private SecretKey key(boolean create) throws Exception {
        KeyStore ks=KeyStore.getInstance("AndroidKeyStore");
        ks.load(null);
        SecretKey existing=(SecretKey)ks.getKey(ALIAS,null);
        if(existing!=null || !create)return existing;
        KeyGenerator g=KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES,"AndroidKeyStore");
        g.init(new KeyGenParameterSpec.Builder(ALIAS,KeyProperties.PURPOSE_ENCRYPT|KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
        return g.generateKey();
    }
    private Cipher cipher() throws Exception {return Cipher.getInstance("AES/GCM/NoPadding");}
    String read(String name) throws Exception {
        String saved=store.getString(name,"");
        if(!saved.startsWith(PREFIX))return saved;
        locked=true;
        int split=saved.indexOf('.',PREFIX.length());
        byte[] iv=Base64.decode(saved.substring(PREFIX.length(),split),Base64.NO_WRAP);
        Cipher c=cipher();
        c.init(Cipher.DECRYPT_MODE,key(false),new GCMParameterSpec(128,iv));
        String value=new String(c.doFinal(Base64.decode(saved.substring(split+1),Base64.NO_WRAP)),StandardCharsets.UTF_8);
        locked=false;
        return value;
    }
    boolean write(String name,String value){
        if(locked)return false;
        try{
            Cipher c=cipher();
            c.init(Cipher.ENCRYPT_MODE,key(true));
            byte[] data=c.doFinal(value.getBytes(StandardCharsets.UTF_8));
            return store.edit().putString(name,PREFIX+Base64.encodeToString(c.getIV(),Base64.NO_WRAP)+"."
                    +Base64.encodeToString(data,Base64.NO_WRAP)).commit();
        }catch(Exception unavailable){return false;}
    }
}
