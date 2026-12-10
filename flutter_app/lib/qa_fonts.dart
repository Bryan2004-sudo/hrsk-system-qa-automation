import 'package:flutter/material.dart';
class GoogleFonts {
  static TextTheme interTextTheme() => const TextTheme();
  static TextStyle inter({FontWeight? fontWeight, Color? color, double? fontSize, double? height, double? letterSpacing}) => TextStyle(fontWeight:fontWeight,color:color,fontSize:fontSize,height:height,letterSpacing:letterSpacing);
  static TextStyle poppins({FontWeight? fontWeight, Color? color, double? fontSize, double? height, double? letterSpacing}) => inter(fontWeight:fontWeight,color:color,fontSize:fontSize,height:height,letterSpacing:letterSpacing);
}
