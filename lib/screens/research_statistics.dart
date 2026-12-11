import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../store.dart';
import '../patient_death_service.dart';
import '../operative_report_store.dart';
import '../research_export.dart';

class ResearchStatisticsPage extends StatefulWidget {
  const ResearchStatisticsPage({super.key});
  @override State<ResearchStatisticsPage> createState()=>_ResearchStatisticsPageState();
}
class _ResearchStatisticsPageState extends State<ResearchStatisticsPage> {
  static const missing='Non renseigné';
  List<Map<String,String>> _patients=[],_cros=[];
  bool _busy=true,_error=false,_lost=false,_exporting=false;
  String _source='Dossiers patients',_procedure='Tous',_asa='Tous',_outcome='Tous',_approach='Tous',_group='Intervention',_age='Tous';
  DateTimeRange? _period;
  StreamSubscription<AuthState>? _auth;
  String? _user;
  @override void initState(){
    super.initState();
    _user=Supabase.instance.client.auth.currentUser?.id;
    _auth=Supabase.instance.client.auth.onAuthStateChange.listen((state){
      if(mounted&&(state.session==null||state.session?.user.id!=_user)){
        setState((){_lost=true;_patients=[];_cros=[];});
      }
    });
    _load();
  }
  @override void dispose(){_auth?.cancel();super.dispose();}
  String _known(String? s)=>s==null||s.trim().isEmpty?missing:s.trim();
  String _ageGroup(String s){
    final n=int.tryParse(s.trim());
    if(n==null||n<0||n>125)return missing;
    if(n<18)return '0-17';
    if(n<40)return '18-39';
    if(n<60)return '40-59';
    if(n<75)return '60-74';
    return '75 et plus';
  }
  String _date(DateTime? d)=>d==null?missing:d.toIso8601String().substring(0,10);
  Future<void> _load() async {
    if(_user==null){setState(()=>_lost=true);return;}
    setState((){_busy=true;_error=false;});
    try{
      final deaths=await PatientDeathService().dates();
      final cro=await OperativeReportDraftStore('huim6',shared:true).load();
      final unique={for(final p in appStore.patients)if((p.fromBlocProgram||p.fromManualAdmission)&&!p.isOmitted)p.id:p};
      final patients=unique.values.map((p){
        final death=deaths[p.id];
        return <String,String>{
          'Intervention':_known(p.standardizedSurgeryType),
          'ASA':_known(p.asaClass),
          'Âge':_ageGroup(p.age),
          'Issue':death!=null?'Décès déclaré':'Vivant (par défaut)',
          'Date':_date(p.operativeAt),
          'Voie d’abord':missing,
          'Contexte':missing,
        };
      }).toList();
      final cros=cro.map((r){
        final ans=Map<String,String>.from(r['answers'] as Map);
        return <String,String>{
          'Intervention':_known(ans['Intervention']),
          'ASA':_known(ans['ASA']),
          'Voie d’abord':_known(ans['Voie d’abord']),
          'Contexte':_known(ans['Contexte']),
          'Âge':missing,
          'Issue':deaths.containsKey(r['patient_ref'])?'Décès déclaré':'Vivant (par défaut)',
          'Date':_date(DateTime.tryParse(ans['Date opératoire']??'')),
        };
      }).toList();
      if(!mounted||_lost)return;
      setState((){_patients=patients;_cros=cros;});
    }catch(_){if(mounted)setState(()=>_error=true);}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  List<Map<String,String>> get _all=>_source=='Dossiers patients'?_patients:_cros;
  List<Map<String,String>> get _filtered=>_all.where((r){
    if(_procedure!='Tous'&&r['Intervention']!=_procedure)return false;
    if(_asa!='Tous'&&r['ASA']!=_asa)return false;
    if(_outcome!='Tous'&&r['Issue']!=_outcome)return false;
    if(_age!='Tous'&&r['Âge']!=_age)return false;
    if(_approach!='Tous'&&r['Voie d’abord']!=_approach)return false;
    if(_period!=null){
      final d=DateTime.tryParse(r['Date']??'');
      if(d==null||d.isBefore(_period!.start)||!d.isBefore(_period!.end.add(const Duration(days:1))))return false;
    }
    return true;
  }).toList();
  Map<String,int> get _counts{
    final counts=<String,int>{};
    for(final r in _filtered){final key=r[_group]??missing;counts.update(key,(n)=>n+1,ifAbsent:()=>1);}
    return Map.fromEntries(counts.entries.toList()..sort((a,b)=>b.value.compareTo(a.value)));
  }
  String get _caption=>'Source : $_source. N = ${_filtered.length}/${_all.length}. Période : ${_period==null?"Toutes":_date(_period!.start)+" au "+_date(_period!.end)}. Intervention : $_procedure. ASA : $_asa. Âge : $_age. Issue : $_outcome. Voie : $_approach. Dossiers chargés uniquement ; dates du programme non assimilées à un acte réalisé ; « Vivant » par défaut = décès non signalé ; ne constitue pas une preuve de survie ni un suivi exhaustif.';
  List<List<String>> get _rows=>[[_group,'Effectif','Pourcentage'],..._counts.entries.map((e)=>[e.key,e.value.toString(),(100*e.value/_filtered.length).toStringAsFixed(1)])];
  Future<void> _export(String type) async {
    if(_exporting||_lost||_filtered.isEmpty)return;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Exporter le tableau ?'),content:const Text('Export agrégé sans nom ni identifiant. Les faibles effectifs peuvent rester identifiants. Réservé aux usages scientifiques autorisés.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Exporter'))]));
    if(ok!=true||!mounted||_lost)return;
    setState(()=>_exporting=true);
    try{
      final rows=_rows,caption=_caption;
      final Uint8List bytes;
      final String mime;
      if(type=='pdf'){bytes=await ResearchExport.pdf(rows,caption);mime='application/pdf';}
      else if(type=='xlsx'){bytes=ResearchExport.xlsx(rows,caption);mime='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';}
      else{bytes=ResearchExport.docx(rows,caption);mime='application/vnd.openxmlformats-officedocument.wordprocessingml.document';}
      if(!mounted||_lost)return;
      final box=context.findRenderObject();
      await Share.shareXFiles([XFile.fromData(bytes,mimeType:mime)],fileNameOverrides:['VISCERA-statistiques.$type'],subject:'VISCERA - Statistiques',sharePositionOrigin:box is RenderBox?box.localToGlobal(Offset.zero)&box.size:null);
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Export impossible.')));}
    finally{if(mounted)setState(()=>_exporting=false);}
  }
  Widget _filter(String label,String value,List<String> options,ValueChanged<String> change)=>Padding(padding:const EdgeInsets.only(bottom:10),child:DropdownButtonFormField<String>(
    key:ValueKey('$label-$value-$_source'),initialValue:options.contains(value)?value:options.first,isExpanded:true,decoration:InputDecoration(labelText:label),items:options.map((s)=>DropdownMenuItem(value:s,child:Text(s,overflow:TextOverflow.ellipsis))).toList(),onChanged:(v){if(v!=null)setState(()=>change(v));}));
  List<String> _options(String field)=>['Tous',...(_all.map((r)=>r[field]??missing).where((s)=>s!='Tous').toSet().toList()..sort())];
  void _reset(){_procedure=_asa=_outcome=_approach=_age='Tous';_period=null;}
  @override Widget build(BuildContext context){
    final n=_filtered.length;
    final deaths=_filtered.where((r)=>r['Issue']=='Décès déclaré').length;
    return Scaffold(appBar:AppBar(title:const Text('Recherche et statistiques')),body:SafeArea(top:false,child:_lost?const Center(child:Text('Session terminée')):ListView(padding:const EdgeInsets.fromLTRB(16,16,16,32),children:[
      const Text('Cohortes et tableaux scientifiques',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
      const Text('Analyse descriptive. Les dossiers du programme peuvent inclure des interventions non réalisées. Les CRO du service sont liés aux dossiers et partagés entre médecins autorisés.'),
      if(_busy)const LinearProgressIndicator(),
      if(_error)ListTile(title:const Text('Données non actualisées'),trailing:TextButton(onPressed:_load,child:const Text('Réessayer'))),
      if(!_busy&&!_error)...[
        Card(child:ExpansionTile(key:const PageStorageKey('research-filters'),initiallyExpanded:true,title:const Text('Filtres de recherche',style:TextStyle(fontWeight:FontWeight.bold)),childrenPadding:const EdgeInsets.fromLTRB(12,0,12,12),children:[
        _filter('Source',_source,['Dossiers patients','CRO du service'],(v){_source=v;_reset();_group='Intervention';}),
        _filter('Intervention',_procedure,_options('Intervention'),(v)=>_procedure=v),
        _filter('ASA',_asa,_options('ASA'),(v)=>_asa=v),
        if(_source=='Dossiers patients')...[
          _filter('Tranche d’âge',_age,_options('Âge'),(v)=>_age=v),
          _filter('Issue',_outcome,_options('Issue'),(v)=>_outcome=v),
        ]else _filter('Voie d’abord',_approach,_options('Voie d’abord'),(v)=>_approach=v),
        Wrap(spacing:8,children:[
          OutlinedButton.icon(icon:const Icon(Icons.date_range),label:Text(_period==null?'Période':_date(_period!.start)+' - '+_date(_period!.end)),onPressed:()async{
            final d=await showDateRangePicker(context:context,firstDate:DateTime(1900),lastDate:DateTime(2100),initialDateRange:_period);
            if(d!=null&&mounted)setState(()=>_period=d);
          }),
          TextButton(onPressed:()=>setState(_reset),child:const Text('Réinitialiser')),
        ]),
        ])),
        const SizedBox(height:12),
        Text('$n / ${_all.length} dossiers sélectionnés',style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
        Text('$deaths décès déclarés · ${n-deaths} vivants par défaut. Le statut par défaut signifie uniquement qu’aucun décès n’a été signalé.'),
        _filter('Ventilation par',_group,_source=='Dossiers patients'?['Intervention','ASA','Âge','Issue']:['Intervention','ASA','Voie d’abord','Contexte'],(v)=>_group=v),
        if(n==0)const Text('Aucun dossier correspondant.'),
        for(final e in _counts.entries) Padding(padding:const EdgeInsets.only(bottom:8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('${e.key} : ${e.value} (${(100*e.value/n).toStringAsFixed(1)} %)'),
          LinearProgressIndicator(value:e.value/n),
        ])),
        if(n>0) Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          const Text('Tableau des résultats',style:TextStyle(fontWeight:FontWeight.bold,fontSize:16)),const SizedBox(height:10),
          Table(columnWidths:const {0:FlexColumnWidth(3),1:FlexColumnWidth(1),2:FlexColumnWidth(1.3)},defaultVerticalAlignment:TableCellVerticalAlignment.middle,border:TableBorder(horizontalInside:BorderSide(color:Theme.of(context).dividerColor)),children:[
            for(final row in _rows)TableRow(children:[for(int i=0;i<row.length;i++)Padding(padding:const EdgeInsets.symmetric(vertical:10,horizontal:4),child:Text(row[i]+(i==2&&row!=_rows.first&&num.tryParse(row[i])!=null?' %':''),textAlign:i==0?TextAlign.start:TextAlign.end,style:TextStyle(fontSize:12,fontWeight:num.tryParse(row[1])==null?FontWeight.bold:FontWeight.normal)))])
          ]),
        ]))),
        if(n>0) Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Exporter le tableau',style:TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:8),Wrap(spacing:8,runSpacing:8,children:[for(final type in ['pdf','xlsx','docx'])OutlinedButton.icon(icon:const Icon(Icons.download_outlined),onPressed:_exporting?null:()=>_export(type),label:Text(type.toUpperCase()))])]))),
        if(_exporting)const LinearProgressIndicator(),
        const SizedBox(height:12),Card(child:Padding(padding:const EdgeInsets.all(12),child:Text(_caption,style:const TextStyle(fontSize:12)))),
      ],
    ])));
  }
}
