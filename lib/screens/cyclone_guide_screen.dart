import 'package:material_ui/material_ui.dart';
import '../settings/app_settings.dart';
import '../settings/strings.dart';

/// Conseils généraux (texte fixe, en français et en anglais). À faire relire et
/// compléter avec les consignes officielles locales avant diffusion.
class CycloneGuideScreen extends StatelessWidget {
  const CycloneGuideScreen({super.key});

  static const _fr = <String, List<String>>{
    'Comprendre les niveaux de l\'application': [
      'Vigilance vent : rafales prévues à partir de 63 km/h.',
      'Tempête violente : rafales à partir de 89 km/h.',
      'Risque cyclonique : rafales à partir de 118 km/h.',
      'Pluies : vigilance dès 50 mm en 24 h, alerte dès 100 mm.',
      'Ces seuils sont indicatifs et calculés depuis les prévisions : ils ne remplacent pas les avis officiels de la météo nationale.',
    ],
    'Avant (saison cyclonique : environ novembre à avril)': [
      'Suivez les bulletins officiels et les consignes de votre commune.',
      'Renforcez le toit, les portes et les fenêtres. Rentrez ou attachez les objets extérieurs.',
      'Préparez de l\'eau potable, des aliments non périssables, une lampe, des piles, une radio et vos médicaments.',
      'Chargez vos téléphones. Mettez vos papiers importants dans un sac étanche.',
      'Repérez un abri solide et un chemin pour y aller, loin des zones inondables.',
    ],
    'Pendant': [
      'Restez à l\'intérieur, loin des fenêtres.',
      'Ne sortez pas quand le vent semble se calmer : cela peut n\'être qu\'une accalmie.',
      'Évitez les cours d\'eau, les ponts et les zones inondées.',
      'Écoutez la radio pour les consignes officielles.',
    ],
    'Après': [
      'Attendez l\'annonce officielle de fin d\'alerte avant de sortir.',
      'Méfiez-vous des fils électriques tombés et des bâtiments abîmés.',
      'L\'eau peut être contaminée : faites-la bouillir ou traitez-la avant de la boire.',
      'Aidez vos voisins et signalez les dégâts aux autorités.',
    ],
  };

  static const _en = <String, List<String>>{
    'Understanding the app’s levels': [
      'Wind watch: gusts forecast from 63 km/h.',
      'Violent storm: gusts from 89 km/h.',
      'Cyclone risk: gusts from 118 km/h.',
      'Rain: watch from 50 mm in 24 hours, alert from 100 mm.',
      'These thresholds are indicative and calculated from the forecast: they do not replace the official notices of the national weather service.',
    ],
    'Before (cyclone season: roughly November to April)': [
      'Follow the official bulletins and your municipality’s instructions.',
      'Reinforce the roof, doors and windows. Bring in or tie down outdoor objects.',
      'Prepare drinking water, non-perishable food, a flashlight, batteries, a radio and your medicines.',
      'Charge your phones. Put important papers in a waterproof bag.',
      'Identify a solid shelter and the way to reach it, away from flood-prone areas.',
    ],
    'During': [
      'Stay indoors, away from windows.',
      'Do not go out when the wind seems to calm: it may only be a lull.',
      'Avoid rivers, bridges and flooded areas.',
      'Listen to the radio for official instructions.',
    ],
    'After': [
      'Wait for the official end-of-alert announcement before going out.',
      'Beware of fallen power lines and damaged buildings.',
      'Water may be contaminated: boil or treat it before drinking.',
      'Help your neighbours and report damage to the authorities.',
    ],
  };

  @override
  Widget build(BuildContext context) {
    final sections = (AppSettings.I.lang == 'en' ? _en : _fr).entries.toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr('guide'))),
      body: ListView(children: [
        for (var i = 0; i < sections.length; i++)
          ExpansionTile(
            initiallyExpanded: i == 0,
            title: Text(sections[i].key),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in sections[i].value)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('•  $line')),
            ],
          ),
      ]),
    );
  }
}