# 05 — Web Application

Put here the code of the **web interface** and the deployment instructions.

## Minimum expected features

1. **Individual prediction**: a form to enter a fictional profile and get a churn score.
2. **KPI forecast**: display of the forecast produced by the LSTM/RNN model.
3. **Summary KPIs**: aggregated indicators shown on the home page.

## Mandatory UML diagrams

- **Global** use case diagram.
- **One single** sequence diagram.
- Class diagram.

Put them in `docs/uml/`.

## Data protection

The application and its repository contain **no data**: no customer row, no identifier, no export. A list of at-risk accounts is only allowed on fictional profiles or behind authentication, on a non-public server.

## Bonus

- **DevOps**: automated tests and continuous integration.
- **Mobile application**.

## Deployment

The application must be **deployed** and reachable by the tutors. Its URL must appear in the main project README.

Free hosting suggestions: Streamlit Community Cloud, Hugging Face Spaces, Render, Railway.

## Suggested structure (Streamlit)

```
05_web_app/
├── app.py               # Streamlit entry point
├── pages/               # additional pages (Streamlit multipage)
├── utils/
│   ├── model.py         # model loading and inference
│   └── preprocessing.py
├── assets/              # logos, screenshots
├── docs/uml/            # UML diagrams
├── tests/               # DevOps bonus
├── requirements.txt     # app-specific dependencies
├── DEPLOY.md            # deployment procedure
└── README.md
```
