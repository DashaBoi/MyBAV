package com.mybav.be.service;

import java.util.*;

/** Names and source codes transcribed from the two supplied 2023-2024 registration PDFs. */
public final class RegistrationReferenceData {
    private RegistrationReferenceData() {}
    public record Teacher(String key,String name) {
        public String uid(){return "mybav-lecturer-"+key;}
        public String email(){return "gv."+key.replace('-','.')+"@mybav.example";}
    }
    public record SourceSection(String code,String course,String teacherKey) {}
    public static final List<Teacher> TEACHERS=List.of(
        new Teacher("le-thi-kim-hue","Lê Thị Kim Huệ"),
        new Teacher("nguyen-thi-thuc","Nguyễn Thị Thục"),
        new Teacher("truong-thi-thuy-duong","Trương Thị Thuỳ Dương"),
        new Teacher("phan-thanh-duc","Phan Thanh Đức"),
        new Teacher("nguyen-phan-tinh","Nguyễn Phan Tình"),
        new Teacher("nguyen-thuy-hai","Nguyễn Thúy Hải"),
        new Teacher("nguyen-thanh-thuy","Nguyễn Thanh Thuỷ"),
        new Teacher("tran-thi-thuc","Trần Thị Thục"),
        new Teacher("nguyen-thi-minh","Nguyễn Thị Minh"),
        new Teacher("nguyen-thi-mai-dung","Nguyễn Thị Mai Dung"),
        new Teacher("kieu-nguyet-kim","Kiều Nguyệt Kim"),
        new Teacher("vu-mai-phuong","Vũ Mai Phương"),
        new Teacher("vu-thi-thu-hien","Vũ Thị Thu Hiền"),
        new Teacher("vu-quoc-huy","Vũ Quốc Huy"),
        new Teacher("nguyen-thi-hong-minh","Nguyễn Thị Hồng Minh"),
        new Teacher("nguyen-thi-thu-trang","Nguyễn Thị Thu Trang"),
        new Teacher("le-cam-tu","Lê Cẩm Tú"),
        new Teacher("le-thi-anh","Lê Thị Anh"),
        new Teacher("nguyen-van-hieu","Nguyễn Văn Hiếu"));
    public static final List<SourceSection> SOURCE_SECTIONS=List.of(
        new SourceSection("231IS52J01","IS52",""),new SourceSection("231IS57J01","IS57",""),
        new SourceSection("231JAP301J01","JAP301",""),new SourceSection("231MAT12J01","MAT12",""),
        new SourceSection("231PLT07J01","PLT07",""),new SourceSection("231SPT01J01","SPT01",""),
        new SourceSection("231PLT07A04","PLT07","le-thi-kim-hue"),
        new SourceSection("231LAW01A03","LAW01","nguyen-thi-thuc"),
        new SourceSection("231MAT12A01","MAT12","truong-thi-thuy-duong"),
        new SourceSection("231IS57A01","IS57","phan-thanh-duc"),
        new SourceSection("231IS52A04","IS52","nguyen-phan-tinh"),
        new SourceSection("231BUS20A01","BUS20","nguyen-thuy-hai"),
        new SourceSection("232IS22J02","IS22","nguyen-thanh-thuy"),
        new SourceSection("232JAP201J01","JAP201","tran-thi-thuc"),
        new SourceSection("232JAP302J01","JAP302","nguyen-thi-minh"),
        new SourceSection("232LAW01J03","LAW01","nguyen-thi-mai-dung"),
        new SourceSection("232MAT13J01","MAT13","kieu-nguyet-kim"),
        new SourceSection("232PLT08J01","PLT08","vu-mai-phuong"),
        new SourceSection("232PLT09J03","PLT09","vu-thi-thu-hien"),
        new SourceSection("232SPT02J01","SPT02","vu-quoc-huy"),
        new SourceSection("232ENG01A01","ENG01","nguyen-thi-hong-minh"),
        new SourceSection("232IS21A01","IS21","nguyen-thi-thu-trang"),
        new SourceSection("232IS22A01","IS22","le-cam-tu"),
        new SourceSection("232MAT13A01","MAT13","kieu-nguyet-kim"),
        new SourceSection("232PLT08A02","PLT08","le-thi-anh"),
        new SourceSection("232PLT09A04","PLT09","nguyen-van-hieu"));
    public static final List<String> COURSE_ORDER=List.of("IS52","IS57","PLT07","IS22","LAW01","IS21");
    public static String baseCourse(String code) {
        String base=code==null?"":code.trim().toUpperCase(Locale.ROOT);
        if(base.endsWith("J"))base=base.substring(0,base.length()-1);
        if(!base.matches("[A-Z]+[0-9]+"))throw new IllegalArgumentException("Invalid course code: "+code);
        return base;
    }
    public static String sectionCode(int year,int semester,String course,int number) {
        if(year<2000||year>2099||semester<1||semester>3||number<1||number>99)throw new IllegalArgumentException("Invalid section code components");
        return String.format(Locale.ROOT,"%02d%d%sJ%02d",year%100,semester,baseCourse(course),number);
    }
    public static String teacherKey(String course,int variant) {
        if(variant<0||variant>1)throw new IllegalArgumentException("Invalid class variant");
        return switch(baseCourse(course)) {
            case "IS52" -> "nguyen-phan-tinh";
            case "IS57" -> "phan-thanh-duc";
            case "PLT07" -> "le-thi-kim-hue";
            case "IS22" -> variant==0?"le-cam-tu":"nguyen-thanh-thuy";
            case "LAW01" -> variant==0?"nguyen-thi-thuc":"nguyen-thi-mai-dung";
            case "IS21" -> "nguyen-thi-thu-trang";
            case "MAT12" -> "truong-thi-thuy-duong";
            case "MAT13" -> "kieu-nguyet-kim";
            default -> throw new IllegalArgumentException("No source lecturer for course: "+course);
        };
    }
}
