import 'package:flutter/material.dart';
import '../models.dart';
import '../patient_death_service.dart';

class PatientDeathPanel extends StatefulWidget {
  const PatientDeathPanel({super.key,required this.patient});
  final PatientCase patient;
  @override State<PatientDeathPanel> createState()=>_PatientDeathPanelState();
}
class _PatientDeathPanelState extends State<PatientDeathPanel> {
  Map<String,dynamic>? _record;
  bool _loading=true, _error=false;
  final _service=PatientDeathService();
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    setState((){_loading=true;_error=false;});
    try {
      final row=await _service.find(widget.patient.id);
      if(mounted)setState(()=>_record=row);
    } catch(_){if(mounted)setState(()=>_error=true);}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  Future<void> _declare() async {
    final controller=TextEditingController();
    DateTime? date;
    final result=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
      title:const Text('Déclarer un décès'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(widget.patient.name,style:const TextStyle(fontWeight:FontWeight.bold)),
        const Text('Saisir uniquement un décès constaté médicalement. Vérifier le dossier et la date avant confirmation.'),
        TextButton.icon(icon:const Icon(Icons.calendar_today),label:Text(date==null?'Choisir la date du décès':date!.toIso8601String().substring(0,10)),onPressed:()async{
          final d=await showDatePicker(context:ctx,initialDate:date??DateTime.now(),firstDate:DateTime(1900),lastDate:DateTime.now());
          if(d!=null&&ctx.mounted)refresh(()=>date=d);
        }),
        TextField(controller:controller,maxLines:3,maxLength:4000,decoration:const InputDecoration(labelText:'Cause / circonstances déclarées',hintText:'Si inconnue, indiquer « Cause non déterminée »'),onChanged:(_)=>refresh((){})),
        const Text('Cette déclaration est tracée et ne constitue ni un certificat de décès ni une sortie administrative.'),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annuler')),
        FilledButton(onPressed:date==null||controller.text.trim().isEmpty?null:()=>Navigator.pop(ctx,true),child:const Text('Confirmer le décès'))],
    )));
    final reason=controller.text.trim();
    controller.dispose();
    if(result!=true||date==null||!mounted)return;
    setState(()=>_loading=true);
    try{
      await _service.declare(widget.patient.id,date!.toIso8601String().substring(0,10),reason);
      await _load();
    }catch(_){if(mounted){setState(()=>_loading=false);ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Déclaration non confirmée. Vérifiez si un décès a déjà été enregistré.')));await _load();}}
  }
  @override Widget build(BuildContext context){
    if(!PatientDeathService.supported(widget.patient.id))return const SizedBox.shrink();
    return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Issue du séjour',style:TextStyle(fontWeight:FontWeight.bold)),
      if(_loading)const LinearProgressIndicator()
      else if(_error)TextButton(onPressed:_load,child:const Text('Impossible de vérifier — Réessayer'))
      else if(_record!=null)...[
        Text('Décès déclaré le ${_record!['death_date']}',style:TextStyle(color:Theme.of(context).colorScheme.error,fontWeight:FontWeight.bold)),
        Text('Cause / circonstances : ${_record!['reason']}'),
      ]else ...[
        const Text('Vivant',style:TextStyle(color:Color(0xFF087C75),fontWeight:FontWeight.bold)),
        const Text('Statut par défaut : aucun décès signalé.',style:TextStyle(fontSize:12)),
        OutlinedButton.icon(onPressed:_declare,icon:const Icon(Icons.report_outlined),label:const Text('Signaler un décès')),
      ],
    ])));
  }
}
