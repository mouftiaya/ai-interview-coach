# InterviewAI – AI Interview Coach

Application Flutter qui simule un entretien d'embauche : l'IA génère une question
selon le poste, le type d'entretien et la difficulté, puis évalue la réponse du
candidat (score, points forts, points à améliorer, réponse suggérée, recommandations).

Travail réalisé dans `challenge_page.dart` (frontend), avec le backend FastAPI
fourni (`/generate`, port 8001) et Ollama (llama3.2).

## Aperçu

### Mode sombre et mode clair

| Mode sombre | Mode clair |
|---|---|
| ![Mode sombre](IMAGE_SOMBRE)<img width="1274" height="622" alt="Capture d’écran (7563)" src="https://github.com/user-attachments/assets/ba64b080-9b58-451b-991a-d9c339519325" />
 | ![Mode clair](IMAGE_CLAIR)<img width="1313" height="621" alt="Capture d’écran (7562)" src="https://github.com/user-attachments/assets/64ae86f5-fa38-48b5-8b01-39db96278a21" />
 |

### Déroulement d'un entretien

Génération d'une question, réponse du candidat, puis évaluation par l'IA
(la page est présentée en deux parties).

| Partie 1 : question et réponse | Partie 2 : évaluation |
|---|---|
| ![Partie 1]<img width="1285" height="615" alt="Capture d’écran (7561)" src="https://github.com/user-attachments/assets/acdcf58e-a077-424a-b4cd-66fc04a8a74b" />
 | ![Partie 2]<img width="1313" height="621" alt="Capture d’écran (7562)" src="https://github.com/user-attachments/assets/4e4491dc-469e-4cc2-b3b0-ef4725a91689" />
 |

## Améliorations apportées

### Interface (design)
- Nouvelle interface en **cartes** : configuration, question, réponse, évaluation.
- **Score affiché en jauge circulaire colorée** (vert ≥ 70, orange ≥ 40, rouge en dessous) avec un libellé (« Great answer », « Good start », « Needs work »).
- Évaluation découpée en **cartes séparées** avec icônes : points forts, points à améliorer, réponse suggérée, recommandations.
- **Mode sombre / mode clair**.
- **Interface adaptative (responsive)** : sur grand écran (≥ 900 px), affichage sur deux colonnes
  (configuration, question et réponse à gauche ; évaluation à droite, avec un message d'attente avant
  le premier résultat). Sur mobile, affichage sur une seule colonne.

### Expérience utilisateur
- **Compteur de mots** sous la zone de réponse.
- **Bouton « Copier »** sur la réponse suggérée.
- **Bouton « Retry »** dans le message d'erreur pour relancer l'action qui a échoué.
- **Textes de chargement explicites** (« Generating question... », « Evaluating your answer... »).
- Bouton **« New question »** après l'évaluation.
- **Validations** : poste obligatoire, question générée avant de répondre, réponse non vide.

### Fonctionnalités
- **Historique de session** : chaque réponse évaluée est ajoutée à une liste (numéro, question, score),
  avec la **moyenne des scores** et un bouton pour effacer l'historique.
  L'historique est conservé en mémoire uniquement (pas de base de données), il disparaît à la fermeture de l'application.

### Fiabilité
- **Lecture robuste de la réponse JSON de l'IA** (suppression des balises Markdown, des virgules en trop),
  avec **une seconde tentative automatique** si la réponse n'est pas lisible.
- **Messages d'erreur clairs** : serveur injoignable (backend arrêté), délai dépassé, réponse illisible.

## Lancer le projet

1. Démarrer Ollama (modèle `llama3.2`).
2. Démarrer le backend : `uvicorn main:app --reload --port 8001`
3. Lancer l'application : `flutter run -d chrome`

## Limites

- Le score est produit par un modèle de langage local : il donne une tendance, ce n'est pas une note exacte.
- L'historique n'est pas sauvegardé entre deux sessions.<img width="1274" height="622" alt="Capture d’écran (7563)" src="https://github.com/user-attachments/assets/f783bee6-8481-4a65-9192-725197edb507" />
