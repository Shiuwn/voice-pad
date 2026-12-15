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
        String token=ask("begin","","").split("\"token\":\"")[1].split("\"")[0];
        String phrase="测试中文输入，Hello 👋";
        assert ask("text",phrase,token).contains(phrase);
        assert ask("text",phrase,token).contains("error");
        assert ask("key","Cmd+Shift+P","").contains("app");
        assert ask("key","Invalid","").contains("error");
        System.out.println("PASS pairing, Unicode, target reuse rejection and shortcuts");
    }
}
