package dev.bloodnative.tour;

import android.util.AtomicFile;
import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.zip.GZIPInputStream;

// IntroDB (ODbL 1.0). Only the public list is requested. Episode matching stays local.
final class IntroTimings {
    private static final int LIMIT=8*1024*1024;
    final long start,end;
    final boolean credits;
    private IntroTimings(long a,long b,boolean outro){start=a;end=b;credits=outro;}

    static ArrayList<IntroTimings> load(File dir,String episode) throws IOException {
        if(!episode.matches("tt[0-9]{1,12}:[1-9][0-9]{0,4}:[1-9][0-9]{0,5}"))return new ArrayList<>();
        String[] parts=episode.split(":");
        String prefix=parts[0]+",f,"+parts[1]+","+parts[2]+",";
        File file=new File(dir,"introdb.csv.gz");
        AtomicFile cache=new AtomicFile(file);
        long age=System.currentTimeMillis()-file.lastModified();
        if(age<0 || age>=604800000L){
            HttpURLConnection c=(HttpURLConnection)new URL("https://data.introdb.app/latest/segments.csv.gz").openConnection();
            c.setInstanceFollowRedirects(false);
            c.setConnectTimeout(5000);
            c.setReadTimeout(7000);
            c.setRequestProperty("Accept-Encoding","identity");
            FileOutputStream out=null;
            try{
                if(c.getResponseCode()!=200 || c.getContentLengthLong()>LIMIT)throw new IOException();
                try(InputStream in=c.getInputStream()){
                    out=cache.startWrite();
                    byte[] buf=new byte[32768];
                    int total=0;
                    for(int n;(n=in.read(buf))!=-1;){
                        if((total+=n)>LIMIT || Thread.currentThread().isInterrupted())throw new IOException();
                        out.write(buf,0,n);
                    }
                }
                cache.finishWrite(out);
                out=null;
            }catch(IOException e){if(out!=null)cache.failWrite(out);}
            finally{c.disconnect();}
        }
        try(InputStream in=cache.openRead(); GZIPInputStream zip=new GZIPInputStream(in,32768)){
            return parse(zip,prefix);
        }
    }

    static ArrayList<IntroTimings> parse(InputStream input,String prefix) throws IOException {
        ArrayList<IntroTimings> list=new ArrayList<>(8);
        byte[] line=new byte[512],chunk=new byte[32768],match=prefix.getBytes(StandardCharsets.US_ASCII);
        int length=0,total=0;
        boolean header=true;
        for(int n;(n=input.read(chunk))!=-1;){
            if((total+=n)>4*LIMIT || Thread.currentThread().isInterrupted())throw new IOException();
            for(int i=0;i<n;i++){
                if(chunk[i]!='\n'){
                    if(length<line.length)line[length]=chunk[i];
                    length++;
                    continue;
                }
                int size=length;
                length=0;
                if(header){
                    if(size>line.length || !new String(line,0,size,StandardCharsets.US_ASCII)
                        .startsWith("imdb_id,is_movie,season,episode,segment,start_ms,end_ms,"))throw new IOException();
                    header=false;
                    continue;
                }
                if(size<=match.length || size>line.length)continue;
                int j=0;
                while(j<match.length && line[j]==match[j])j++;
                if(j!=match.length)continue;
                String[] fields=new String(line,j,size-j,StandardCharsets.US_ASCII).split(",",4);
                if(fields.length<3 || !(fields[0].equals("intro") || fields[0].equals("outro")))continue;
                try{
                    long a=Long.parseLong(fields[1]),b=Long.parseLong(fields[2]);
                    if(a>=0 && b>a && b<=43200000 && b-a<=600000)list.add(new IntroTimings(a,b,fields[0].equals("outro")));
                }catch(NumberFormatException ignored){}
                if(list.size()==8)return list;
            }
        }
        return list;
    }

    static IntroTimings active(ArrayList<IntroTimings> list,long position,long duration){
        if(duration<=0)return null;
        for(IntroTimings t:list)if(t.end>duration+5000)return null;
        for(IntroTimings t:list)if(position>=t.start && position<t.end && t.credits==(t.start>=duration/2)
            && (t.credits || t.end<duration))return t;
        return null;
    }
}
