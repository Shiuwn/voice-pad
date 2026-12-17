package pad.voice;

import java.io.FileInputStream;
import java.nio.file.*;
import java.util.*;
import java.util.regex.*;

public class LanguageTest {
    public static void main(String[] args)throws Exception{
        String base="android/src/pad/voice/";
        String catalog="android/assets/ui.tsv";
        Set<String> keys=new HashSet<>();
        Pattern tr=Pattern.compile("\\btr\\(\"[^\"]*\",\\s*\"([^\"]*)\"\\)");
        for(String name:List.of("Main","Link","Language","Offline")){
            Matcher matcher=tr.matcher(Files.readString(Path.of(base+name+".java")));
            while(matcher.find())keys.add(matcher.group(1).stripTrailing());
        }
        String locales=Files.readString(Path.of("android/res/xml/locales_config.xml"));
        for(String locale:Language.codes.subList(1,Language.codes.size())){
            assert locales.contains("name=\""+locale);
            Language.load(locale,new FileInputStream(catalog));
            assert locale.equals(Language.code);
            for(String line:Files.readAllLines(Path.of(catalog))){
                String[] row=line.split("\\t",-1);
                if(locale.equals("zh"))assert keys.remove(row[0]):row[0];
                else{
                    String actual=Language.tr("中文",row[0]);
                    assert !actual.isBlank();
                    assert actual.equals(row[Language.codes.indexOf(locale)-2]);
                }
            }
        }
        assert keys.isEmpty():keys;
    }
}
