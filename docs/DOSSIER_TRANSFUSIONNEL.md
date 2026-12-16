# Dossier transfusionnel VISCERA (prototype)

Menu du dossier patient > Transfusion, ou raccourci dans la synthèse.
Historique par séjour, classé par CGR, PFC, plaquettes et autre PSL. Chaque
demande a ses propres informations de prescription, états et contrôles
documentaires. Une demande correspond à un type de PSL. Une annulation reste
dans l'historique ; aucune suppression physique n'est exposée au client.
Les références BLOC et MANUAL explicitement liées par VISCERA sont réunies ;
aucune fusion par nom ou date de naissance, ni entre séjours indépendants.
Les dossiers archivés sont consultables. L'enregistrement exige une session
approuvée et le cloisonnement HUIM6, avec historique serveur des modifications
et contrôle de version sur les mises à jour.

## Avant mise en service
- Appliquer la migration 20261216193000 sur un environnement de test Supabase.
- Tester avec des dossiers fictifs : personnel approuvé vs non approuvé,
  absence de session, deux patients distincts, édition concurrente, lien
  MANUAL/BLOC créé après une première demande.
- Faire valider les écrans, les documents et les critères d'applicabilité par
  l'équipe de transfusion / hémovigilance HUIM6. Le dossier est un suivi
  documentaire, pas un logiciel de délivrance ou un contrôle de compatibilité.
- Les fiches officielles, signatures/cachets et résultats de laboratoire ne
  sont ni créés ni remplacés par les cases cochées. Les références et notes
  permettent de les documenter. Aucune transmission automatique.
- La durée de validité de la RAI et les règles spécifiques au produit sont
  à définir avec les procédures locales. Aucune alerte ne constitue un
  feu vert médical. Ne pas utiliser en production avant validation.
