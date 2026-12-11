import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

String _xml(String s) => s.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'),'').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;').replaceAll("'",'&apos;');
Uint8List _zip(Map<String,String> files) {
  final archive=Archive();
  for(final e in files.entries){final b=utf8.encode(e.value);archive.addFile(ArchiveFile(e.key,b.length,b));}
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
const _rels='http://schemas.openxmlformats.org/package/2006/relationships';
const _office='http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const _ct='http://schemas.openxmlformats.org/package/2006/content-types';
String _root(String path)=>'<Relationships xmlns="$_rels"><Relationship Id="rId1" Type="$_office/officeDocument" Target="$path"/></Relationships>';
const _head='<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
class ResearchExport {
  static Future<Uint8List> pdf(List<List<String>> rows,String caption) async {
    final doc=pw.Document();
    doc.addPage(pw.MultiPage(pageFormat:PdfPageFormat.a4,build:(_)=>[
      pw.Text('VISCERA - Statistiques descriptives',style:pw.TextStyle(fontSize:18,fontWeight:pw.FontWeight.bold)),
      pw.SizedBox(height:8),pw.Text(caption),pw.SizedBox(height:12),
      pw.TableHelper.fromTextArray(headers:rows.first,data:rows.skip(1).toList(),headerDecoration:const pw.BoxDecoration(color:PdfColors.grey300),cellStyle:const pw.TextStyle(fontSize:9)),
    ]));
    return doc.save();
  }
  static Uint8List xlsx(List<List<String>> rows,String caption){
    final all=[['VISCERA - Statistiques descriptives'],[caption],...rows];
    final sheet=StringBuffer('$_head<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>');
    for(var i=0;i<all.length;i++){
      sheet.write('<row r="${i+1}">');
      for(var j=0;j<all[i].length;j++){
        final ref='${String.fromCharCode(65+j)}${i+1}'; final val=all[i][j];
        if(i>=3&&j>0&&num.tryParse(val)!=null){sheet.write('<c r="$ref"><v>${_xml(val)}</v></c>');}
        else{sheet.write('<c r="$ref" t="inlineStr"><is><t xml:space="preserve">${_xml(val)}</t></is></c>');}
      }
      sheet.write('</row>');
    }
    sheet.write('</sheetData></worksheet>');
    return _zip({
      '[Content_Types].xml':'$_head<Types xmlns="$_ct"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>',
      '_rels/.rels':_root('xl/workbook.xml'),
      'xl/workbook.xml':'$_head<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="$_office"><sheets><sheet name="Statistiques" sheetId="1" r:id="rId1"/></sheets></workbook>',
      'xl/_rels/workbook.xml.rels':'<Relationships xmlns="$_rels"><Relationship Id="rId1" Type="$_office/worksheet" Target="worksheets/sheet1.xml"/></Relationships>',
      'xl/worksheets/sheet1.xml':sheet.toString(),
    });
  }
  static Uint8List docx(List<List<String>> rows,String caption){
    String para(String s)=>'<w:p><w:r><w:t xml:space="preserve">${_xml(s)}</w:t></w:r></w:p>';
    final body=StringBuffer('$_head<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>');
    body.write(para('VISCERA - Statistiques descriptives'));body.write(para(caption));
    body.write('<w:tbl><w:tblPr><w:tblW w:w="0" w:type="auto"/><w:tblBorders><w:top w:val="single"/><w:left w:val="single"/><w:bottom w:val="single"/><w:right w:val="single"/><w:insideH w:val="single"/><w:insideV w:val="single"/></w:tblBorders></w:tblPr><w:tblGrid>${List.filled(rows.first.length,'<w:gridCol w:w="2400"/>').join()}</w:tblGrid>');
    for(final row in rows){body.write('<w:tr>');for(final c in row){body.write('<w:tc>${para(c)}</w:tc>');}body.write('</w:tr>');}
    body.write('</w:tbl><w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/></w:sectPr></w:body></w:document>');
    return _zip({
      '[Content_Types].xml':'$_head<Types xmlns="$_ct"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>',
      '_rels/.rels':_root('word/document.xml'),'word/document.xml':body.toString(),
    });
  }
}
