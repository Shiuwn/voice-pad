package pad.voice;
import java.util.*;
import java.io.*;
class Check {
    static Link link=new Link("127.0.0.1|"+Base64.getEncoder().encodeToString(new byte[32]));
    static String ask(String op,String value,String token)throws Exception{
        return link.send(String.format("{\"op\":\"%s\",\"value\":\"%s\",\"token\":\"%s\"}",op,value,token),39682);
    }
    public static void main(String[] args)throws Exception{
        try{ask("status","","");throw new AssertionError("accepted wrong key");}catch(EOFException expected){}
        byte[] key=new byte[32];Arrays.fill(key,(byte)42);
        link=new Link("127.0.0.1|"+Base64.getEncoder().encodeToString(key));
        String pair="127.0.0.1|"+Base64.getEncoder().encodeToString(key);
        assert new Link(pair).local6==null;
        assert new Link(pair+"|fe80::a:b").local6.isLinkLocalAddress();
        for(String bad:new String[]{"::1","example.org","2001:db8::1","fe80::1%en0"}){
            try{new Link(pair+"|"+bad);throw new AssertionError("invalid local address");}
            catch(IllegalArgumentException expected){}
        }
        Link failover=new Link(pair+"|fe80::1"){
            @Override String exchange(String msg,int port,javax.net.SocketFactory f,java.net.NetworkInterface nic,boolean six)throws Exception{
                if(!six)throw new java.net.SocketTimeoutException();
                return "v6";
            }
        };
        java.net.NetworkInterface loop=java.net.NetworkInterface.getByName("lo0");
        assert failover.send("test",39682,null,loop).equals("v6");
        failover.stage="认证";
        try{failover.send("test",39682,null,loop);throw new AssertionError("replayed after sending");}
        catch(java.net.SocketTimeoutException expected){}
        String token=ask("begin","","").split("\"token\":\"")[1].split("\"")[0];
        String phrase="测试中文输入，Hello 👋";
        assert ask("text",phrase,token).contains(phrase);
        assert ask("text",phrase,token).contains("error");
        assert ask("status","","").contains("\"submit\":\"1\"");
        assert ask("submit",phrase,"").contains("error");
        String once=ask("begin","","").split("\"token\":\"")[1].split("\"")[0];
        assert ask("submit",phrase,once).contains("\"submitted\":\"1\"");
        assert ask("submit",phrase,once).contains("error");
        assert ask("audio",Base64.getEncoder().encodeToString(new byte[96000]),"").contains("未安装模型");
        assert ask("key","Cmd+Shift+P","").contains("app");
        assert ask("key","F7","").contains("app");
        assert ask("key","Ctrl+C","").contains("app");
        assert link.send("{\"op\":\"key\",\"value\":\"Ctrl+C\",\"target\":\"wrong app\"}",39682).contains("error");
        assert ask("key","Invalid","").contains("error");
        System.out.println("PASS pairing, Unicode, target reuse rejection and shortcuts");
    }
}
