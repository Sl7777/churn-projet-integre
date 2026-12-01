# Projet Intégré — Analyse et Prédiction du Churn Client

> **École** : ESPRIT School of Business — Licence 3 Business Computing BI
> **Tuteurs** : Aymen Ben Brik et Hela Hammami
> **Année** : 2026

Solution décisionnelle de bout en bout pour comprendre, mesurer et anticiper le churn :
analyse des données → ETL Talend → entrepôt PostgreSQL → reporting Power BI →
modèles prédictifs (LSTM/RNN + Machine Learning) → application web déployée.

**Application déployée** : _à compléter (URL)_

## Équipe

| Nom | Rôle principal | Branche |
|---|---|---|
| _À compléter_ | Compréhension des données + ETL Talend | `feature/etl` |
| _À compléter_ | Data Warehouse + Power BI / DAX | `feature/dwh-powerbi` |
| _À compléter_ | Série temporelle (LSTM/RNN) | `feature/time-series` |
| _À compléter_ | ML churn + application web + UML | `feature/ml-webapp` |

## Structure du dépôt

| Dossier | Contenu |
|---|---|
| `01_etl/` | Analyse univariée (notebooks), jobs Talend exportés, schéma du flux |
| `02_data_warehouse/` | Scripts SQL PostgreSQL, modèle en étoile, contrôles de chargement |
| `03_power_bi/` | Captures et documentation des mesures DAX (`.pbix` remis hors GitHub) |
| `04_machine_learning/` | Notebooks série temporelle (LSTM/RNN) et churn |
| `05_web_app/` | Application web, diagrammes UML, déploiement |
| `06_rapport/` | Sources et PDF final du rapport |
| `07_presentation/` | Slides de soutenance |
| `docs/` | Guide de travail de l'équipe |
| `data/` | **Local uniquement, ignoré par git** (voir `data/README.md`) |

## Installation

Prérequis : Python **3.11 ou 3.12** (TensorFlow), Git, PostgreSQL + pgAdmin, Talend, Power BI Desktop.

```bash
git clone <url-du-depot>
cd churn-projet-integre
python3.12 -m venv venv
source venv/bin/activate        # Windows : venv\Scripts\activate
pip install -r requirements.txt
```

Puis copier les fichiers de données dans `data/` (voir `data/README.md`).

## Règles

- Aucune donnée dans le dépôt : `data/`, `*.csv`, `*.xlsx`, `*.pkl`, `*.pbix` sont ignorés.
- Aucune tentative de ré-identification, aucune hypothèse sur l'origine des données.
- L'application publique n'affiche que des agrégats et des profils fictifs.
- Chaque membre travaille sur sa branche `feature/...` et ouvre une Pull Request vers `main`.

## Livrables

1. Lien du dépôt GitHub · 2. Rapport PDF (`06_rapport/`) · 3. Slides (`07_presentation/`) ·
4. URL de l'application · 5. Diagrammes UML (`05_web_app/docs/uml/`)
