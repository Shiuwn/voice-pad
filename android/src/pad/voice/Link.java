package pad.voice;

import static pad.voice.Language.tr;

import java.net.*;
import java.io.*;
import java.security.SecureRandom;
import java.util.*;
import javax.crypto.*;
import javax.crypto.spec.*;
import static java.nio.charset.StandardCharsets.UTF_8;

class Link {
    final String host;
    boolean audio;
    final Inet6Address local6;
    String transport="IPv4";
    static volatile boolean prefer6;
    String attempts="";
    static Inet6Address parse6(String raw){
        if(!raw.matches("(?i)fe80:[0-9a-f:]{2,34}"))throw new IllegalArgumentException();
        try{
            InetAddress a=InetAddress.getByName(raw);
            if(a instanceof Inet6Address && a.isLinkLocalAddress())return (Inet6Address)a;
        }catch(UnknownHostException ignored){}
        throw new IllegalArgumentException();
    }
    String stage=tr("连接", "Connect");
    String diagnosis(Exception e){
        String reason;
        if(e instanceof SocketTimeoutException) reason=stage+tr("超时", " timed out");
        else if(e instanceof NoRouteToHostException) reason=tr("无法到达电脑，请检查 Wi-Fi", "Computer unreachable. Check Wi-Fi.");
        else if(e instanceof ConnectException) reason=tr("连接失败，请检查电脑是否在线", "Connection failed. Check computer.");
        else if(e instanceof EOFException && stage.equals(tr("认证", "Authentication"))) reason=tr("认证中断，请重新扫码", "Authentication interrupted. Scan again.");
        else if(e instanceof SecurityException) reason=tr("请允许声键访问局域网", "Allow local network access");
        else reason=stage+tr("失败 · ", " failed · ")+e.getClass().getSimpleName();
        return "○  "+host+" · "+attempts+transport+" "+reason;
    }
    private final SecretKeySpec key;
    Link(String pair) {
        String[] f=pair.split("[|]",-1);
        if((f.length!=2 && f.length!=3) || !f[0].matches("[0-9]{1,3}(\\.[0-9]{1,3}){3}")) throw new IllegalArgumentException();
        host=f[0];
        for(String field:host.split("[.]"))if(Integer.parseInt(field)>255)throw new IllegalArgumentException();
        local6=f.length==3?parse6(f[2]):null;
        byte[] bytes=Base64.getDecoder().decode(f[1]);
        if(bytes.length!=32) throw new IllegalArgumentException();
        key=new SecretKeySpec(bytes,"AES");
    }
    String send(String json,int port)throws Exception {
        return send(json,port,null,null);
    }
    String send(String json,int port,javax.net.SocketFactory wifi,NetworkInterface iface)throws Exception{
        boolean first6=prefer6 && local6!=null && iface!=null;
        try{
            return exchange(json,port,wifi,iface,first6);
        }catch(IOException ex){
            // Never repeat a command once the request might have been sent.
            if(local6==null || iface==null || !(stage.equals(tr("连接", "Connect"))||stage.equals(tr("等待电脑响应", "Waiting for computer"))))throw ex;
            attempts=transport+(ex instanceof SocketTimeoutException?tr(" 超时，", " timed out, "):tr(" 不通，", " unreachable, "));
            return exchange(json,port,wifi,iface,!first6);
        }
    }
    String exchange(String json,int port,javax.net.SocketFactory wifi,NetworkInterface iface,boolean v6)throws Exception{
        stage=tr("连接", "Connect");
        transport=v6?"IPv6":"IPv4";
        InetAddress target=v6?Inet6Address.getByAddress(null,local6.getAddress(),iface.getIndex()):InetAddress.getByName(host);
        try(Socket s=wifi==null?new Socket(Proxy.NO_PROXY):wifi.createSocket()){
            s.connect(new InetSocketAddress(target,port),2000);
            s.setSoTimeout(3500);
            DataInputStream in=new DataInputStream(s.getInputStream());
            DataOutputStream out=new DataOutputStream(s.getOutputStream());
            byte[] challenge=new byte[32],iv=new byte[12];
            stage=tr("等待电脑响应", "Waiting for computer");
            in.readFully(challenge);
            stage=tr("加密", "Encryption");
            new SecureRandom().nextBytes(iv);
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE,key,new GCMParameterSpec(128,iv));
            cipher.updateAAD(challenge);cipher.updateAAD(new byte[]{0});
            byte[] body=cipher.doFinal(json.getBytes(UTF_8));
            out.writeInt(body.length+12);out.write(iv);out.write(body);out.flush();
            stage=tr("认证", "Authentication");if(audio)s.setSoTimeout(240000);
            int size=in.readInt();
            if(size<28 || size>65536) throw new IOException();
            body=new byte[size-12];in.readFully(iv);in.readFully(body);
            stage=tr("解密", "Decryption");
            cipher.init(Cipher.DECRYPT_MODE,key,new GCMParameterSpec(128,iv));
            cipher.updateAAD(challenge);cipher.updateAAD(new byte[]{1});
            String reply=new String(cipher.doFinal(body),UTF_8);
            prefer6=v6;
            return reply;
        }
    }
}
