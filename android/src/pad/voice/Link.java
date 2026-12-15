package pad.voice;

import java.net.*;
import java.io.*;
import java.security.SecureRandom;
import java.util.*;
import javax.crypto.*;
import javax.crypto.spec.*;
import static java.nio.charset.StandardCharsets.UTF_8;

class Link {
    final String host;
    String stage="连接";
    String diagnosis(Exception e){
        String reason;
        if(e instanceof SocketTimeoutException) reason=stage+"超时";
        else if(e instanceof NoRouteToHostException) reason="无法到达 Mac，请检查 Wi-Fi";
        else if(e instanceof ConnectException) reason="连接失败，请检查 Mac 是否在线";
        else if(e instanceof EOFException && stage.equals("认证")) reason="认证中断，请重新扫码";
        else if(e instanceof SecurityException) reason="请允许声键访问局域网";
        else reason=stage+"失败 · "+e.getClass().getSimpleName();
        return "○  "+host+" · "+reason;
    }
    private final SecretKeySpec key;
    Link(String pair) {
        String[] f=pair.split("[|]",-1);
        if(f.length!=2 || !f[0].matches("[0-9]{1,3}(\\.[0-9]{1,3}){3}")) throw new IllegalArgumentException();
        host=f[0];
        byte[] bytes=Base64.getDecoder().decode(f[1]);
        if(bytes.length!=32) throw new IllegalArgumentException();
        key=new SecretKeySpec(bytes,"AES");
    }
    String send(String json,int port)throws Exception {
        try(Socket s=new Socket()){
            stage="连接";
            s.connect(new InetSocketAddress(host,port),2000);
            s.setSoTimeout(3500);
            DataInputStream in=new DataInputStream(s.getInputStream());
            DataOutputStream out=new DataOutputStream(s.getOutputStream());
            byte[] challenge=new byte[32],iv=new byte[12];
            stage="等待 Mac 响应";
            in.readFully(challenge);
            stage="加密";
            new SecureRandom().nextBytes(iv);
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE,key,new GCMParameterSpec(128,iv));
            cipher.updateAAD(challenge);cipher.updateAAD(new byte[]{0});
            byte[] body=cipher.doFinal(json.getBytes(UTF_8));
            out.writeInt(body.length+12);out.write(iv);out.write(body);out.flush();
            stage="认证";
            int size=in.readInt();
            if(size<28 || size>65536) throw new IOException();
            body=new byte[size-12];in.readFully(iv);in.readFully(body);
            stage="解密";
            cipher.init(Cipher.DECRYPT_MODE,key,new GCMParameterSpec(128,iv));
            cipher.updateAAD(challenge);cipher.updateAAD(new byte[]{1});
            return new String(cipher.doFinal(body),UTF_8);
        }
    }
}
