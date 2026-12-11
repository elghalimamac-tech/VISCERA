import 'package:flutter/material.dart';
import 'screens/operative_registry_preview.dart';
import 'theme.dart';

void main() => runApp(MaterialApp(
  title: 'VISCERA — Démo registre CRO',
  debugShowCheckedModeBanner: false,
  theme: visceraTheme(),
  home: const OperativeRegistryPreview(),
));
