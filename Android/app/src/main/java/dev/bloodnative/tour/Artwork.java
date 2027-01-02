package dev.bloodnative.tour;

import java.io.*;
import java.nio.file.*;
import java.util.Arrays;
import java.util.Comparator;

final class Artwork {
    private static final int LIMIT=3*1024*1024;
    private static final long TTL=24*60*60*1000L;
    // Cache only public, canonical Desktop artwork. Provider URLs never become filenames.
    static byte[] read(File dir,String url,String cdn) throws IOException {
        String path=url.startsWith(cdn+"/")?url.substring(cdn.length()):"";
        if(!path.matches("/(poster/small|background/medium)/tt[0-9]{1,14}/img"))
            return Catalog.read(url,LIMIT);
        File file=new File(dir,path.replace('/','_'));
        if(file.length()>0 && file.length()<=LIMIT && System.currentTimeMillis()-file.lastModified()<TTL){
            try{return Files.readAllBytes(file.toPath());}catch(IOException ignored){}
        }
        byte[] image=Catalog.read(url,LIMIT);
        if(Thread.currentThread().isInterrupted())return image;
        try{
            Files.createDirectories(dir.toPath());
            File tmp=File.createTempFile("img",null,dir);
            try{
                Files.write(tmp.toPath(),image);
                Files.move(tmp.toPath(),file.toPath(),StandardCopyOption.REPLACE_EXISTING);
            }finally{tmp.delete();}
            trim(dir);
        }catch(IOException ignored){}
        return image;
    }
    private static synchronized void trim(File dir){
        File[] files=dir.listFiles((d,name)->name.startsWith("_"));
        if(files==null)return;
        long bytes=0;
        for(File f:files)bytes+=f.length();
        if(bytes<=24*1024*1024 && files.length<=400)return;
        Arrays.sort(files,Comparator.comparingLong(File::lastModified));
        for(int i=0;i<files.length && (bytes>20*1024*1024 || files.length-i>350);i++){
            long size=files[i].length();
            if(files[i].delete())bytes-=size;
        }
    }
}
