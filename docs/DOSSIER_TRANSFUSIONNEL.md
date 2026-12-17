# Dossier transfusionnel VISCERA (prototype)

Menu du dossier patient > Transfusion, raccourci dans la synthèse ou icône sang
permanente dans l’en-tête, quelle que soit la rubrique. Création autorisée du
patient programmé jusqu'à la préparation de sortie (pré-, per- et
postopératoire), sans dépendre de l’admission physique ou du CRO. Les dossiers
sortis et non admis restent consultables.
Historique par séjour, classé par CGR, PFC, plaquettes et autre PSL. Chaque
demande a ses propres informations de prescription, états et contrôles
documentaires. Une demande correspond à un type de PSL. Une annulation reste
dans l'historique ; aucune suppression physique n'est exposée au client.
Les références BLOC et MANUAL explicitement liées par VISCERA sont réunies ;
aucune fusion par nom ou date de naissance, ni entre séjours indépendants.
Les dossiers archivés sont consultables. L'enregistrement exige une session
approuvée et le cloisonnement HUIM6, avec historique serveur des modifications
et contrôle de version sur les mises à jour.

## Vérification et envoi
Deux cases explicites par demande : vérification des documents effectuée et
envoi réel confirmé par le soignant. Elles sont indépendantes des alertes ;
cocher l'une ne coche jamais l'autre. L'envoi n'est pas déclenché par l'application.
Chaque confirmation est horodatée côté serveur avec l'identité authentifiée.
Une modification des données de prescription réinitialise les deux cases dans
l'éditeur ; une modification des informations de contrôle réinitialise la
vérification des documents. Les versions précédentes restent dans le journal
serveur. Brouillon devient Transmise lorsque l'envoi est confirmé ; les états
ultérieurs (livraison, clôture, annulation) sont conservés.

## Avant mise en service
- Appliquer la migrations 20261216193000 puis 20261217010000 sur un environnement de test Supabase.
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
