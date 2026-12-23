// Simple numbering for non-book documents
#let equation-numbering = "(1)"
#let callout-numbering = "1"
#let subfloat-numbering(n-super, subfloat-idx) = {
  numbering("1a", n-super, subfloat-idx)
}

// Theorem configuration for theorion
// Simple numbering for non-book documents (no heading inheritance)
#let theorem-inherited-levels = 0

// Theorem numbering format (can be overridden by extensions for appendix support)
// This function returns the numbering pattern to use
#let theorem-numbering(loc) = "1.1"

// Default theorem render function
#let theorem-render(prefix: none, title: "", full-title: auto, body) = {
  if full-title != "" and full-title != auto and full-title != none {
    strong[#full-title.]
    h(0.5em)
  }
  body
}
// Some definitions presupposed by pandoc's typst output.
#let content-to-string(content) = {
  if content.has("text") {
    content.text
  } else if content.has("children") {
    content.children.map(content-to-string).join("")
  } else if content.has("body") {
    content-to-string(content.body)
  } else if content == [ ] {
    " "
  }
}

#let horizontalrule = line(start: (25%,0%), end: (75%,0%))

#let endnote(num, contents) = [
  #stack(dir: ltr, spacing: 3pt, super[#num], contents)
]

#show terms.item: it => block(breakable: false)[
  #text(weight: "bold")[#it.term]
  #block(inset: (left: 1.5em, top: -0.4em))[#it.description]
]

// Some quarto-specific definitions.

#show raw.where(block: true): set block(
    fill: luma(230),
    width: 100%,
    inset: 8pt,
    radius: 2pt
  )

#let block_with_new_content(old_block, new_content) = {
  let fields = old_block.fields()
  let _ = fields.remove("body")
  if fields.at("below", default: none) != none {
    // TODO: this is a hack because below is a "synthesized element"
    // according to the experts in the typst discord...
    fields.below = fields.below.abs
  }
  block.with(..fields)(new_content)
}

#let empty(v) = {
  if type(v) == str {
    // two dollar signs here because we're technically inside
    // a Pandoc template :grimace:
    v.matches(regex("^\\s*$")).at(0, default: none) != none
  } else if type(v) == content {
    if v.at("text", default: none) != none {
      return empty(v.text)
    }
    for child in v.at("children", default: ()) {
      if not empty(child) {
        return false
      }
    }
    return true
  }

}

// Subfloats
// This is a technique that we adapted from https://github.com/tingerrr/subpar/
#let quartosubfloatcounter = counter("quartosubfloatcounter")

#let quarto_super(
  kind: str,
  caption: none,
  label: none,
  supplement: str,
  position: none,
  subcapnumbering: "(a)",
  body,
) = {
  context {
    let figcounter = counter(figure.where(kind: kind))
    let n-super = figcounter.get().first() + 1
    set figure.caption(position: position)
    [#figure(
      kind: kind,
      supplement: supplement,
      caption: caption,
      {
        show figure.where(kind: kind): set figure(numbering: _ => {
          let subfloat-idx = quartosubfloatcounter.get().first() + 1
          subfloat-numbering(n-super, subfloat-idx)
        })
        show figure.where(kind: kind): set figure.caption(position: position)
        show figure.where(kind: kind): set figure(outlined: false)

        show figure: it => {
          let num = numbering(subcapnumbering, n-super, quartosubfloatcounter.get().first() + 1)
          show figure.caption: it => block({
            num.slice(2) // I don't understand why the numbering contains output that it really shouldn't, but this fixes it shrug?
            [ ]
            it.body
          })

          quartosubfloatcounter.step()
          it
          counter(figure.where(kind: it.kind)).update(n => n - 1)
        }

        quartosubfloatcounter.update(0)
        body
      }
    )#label]
  }
}

// callout rendering
// this is a figure show rule because callouts are crossreferenceable
#show figure: it => {
  if type(it.kind) != str {
    return it
  }
  let kind_match = it.kind.matches(regex("^quarto-callout-(.*)")).at(0, default: none)
  if kind_match == none {
    return it
  }
  let kind = kind_match.captures.at(0, default: "other")
  kind = upper(kind.first()) + kind.slice(1)
  // now we pull apart the callout and reassemble it with the crossref name and counter

  // when we cleanup pandoc's emitted code to avoid spaces this will have to change
  let old_callout = it.body.children.at(1).body.children.at(1)
  let old_title_block = old_callout.body.children.at(0)
  let children = old_title_block.body.body.children
  let old_title = if children.len() == 1 {
    children.at(0)  // no icon: title at index 0
  } else {
    children.at(1)  // with icon: title at index 1
  }

  // TODO use custom separator if available
  // Use the figure's counter display which handles chapter-based numbering
  // (when numbering is a function that includes the heading counter)
  let callout_num = it.counter.display(it.numbering)
  let new_title = if empty(old_title) {
    [#kind #callout_num]
  } else {
    [#kind #callout_num: #old_title]
  }

  let new_title_block = block_with_new_content(
    old_title_block,
    block_with_new_content(
      old_title_block.body,
      if children.len() == 1 {
        new_title  // no icon: just the title
      } else {
        children.at(0) + new_title  // with icon: preserve icon block + new title
      }))

  align(left, block_with_new_content(old_callout,
    block(below: 0pt, new_title_block) +
    old_callout.body.children.at(1)))
}

// 2023-10-09: #fa-icon("fa-info") is not working, so we'll eval "#fa-info()" instead
#let callout(body: [], title: "Callout", background_color: rgb("#dddddd"), icon: none, icon_color: black, body_background_color: white) = {
  block(
    breakable: false, 
    fill: background_color, 
    stroke: (paint: icon_color, thickness: 0.5pt, cap: "round"), 
    width: 100%, 
    radius: 2pt,
    block(
      inset: 1pt,
      width: 100%, 
      below: 0pt, 
      block(
        fill: background_color,
        width: 100%,
        inset: 8pt)[#if icon != none [#text(icon_color, weight: 900)[#icon] ]#title]) +
      if(body != []){
        block(
          inset: 1pt, 
          width: 100%, 
          block(fill: body_background_color, width: 100%, inset: 8pt, body))
      }
    )
}


// syntax highlighting functions from skylighting:
/* Function definitions for syntax highlighting generated by skylighting: */
#let EndLine() = raw("\n")
#let Skylighting(fill: none, number: false, start: 1, sourcelines) = {
   let blocks = []
   let lnum = start - 1
   let bgcolor = rgb("#f1f3f5")
   for ln in sourcelines {
     if number {
       lnum = lnum + 1
       blocks = blocks + box(width: if start + sourcelines.len() > 999 { 30pt } else { 24pt }, text(fill: rgb("#aaaaaa"), [ #lnum ]))
     }
     blocks = blocks + ln + EndLine()
   }
   block(fill: bgcolor, width: 100%, inset: 8pt, radius: 2pt, blocks)
}
#let AlertTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let AnnotationTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let AttributeTok(s) = text(fill: rgb("#657422"),raw(s))
#let BaseNTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let BuiltInTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let CharTok(s) = text(fill: rgb("#20794d"),raw(s))
#let CommentTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let CommentVarTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))
#let ConstantTok(s) = text(fill: rgb("#8f5902"),raw(s))
#let ControlFlowTok(s) = text(weight: "bold",fill: rgb("#003b4f"),raw(s))
#let DataTypeTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let DecValTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let DocumentationTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))
#let ErrorTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let ExtensionTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let FloatTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let FunctionTok(s) = text(fill: rgb("#4758ab"),raw(s))
#let ImportTok(s) = text(fill: rgb("#00769e"),raw(s))
#let InformationTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let KeywordTok(s) = text(weight: "bold",fill: rgb("#003b4f"),raw(s))
#let NormalTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let OperatorTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let OtherTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let PreprocessorTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let RegionMarkerTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let SpecialCharTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let SpecialStringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let StringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let VariableTok(s) = text(fill: rgb("#111111"),raw(s))
#let VerbatimStringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let WarningTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))



#let article(
  title: none,
  subtitle: none,
  authors: none,
  keywords: (),
  date: none,
  abstract-title: none,
  abstract: none,
  thanks: none,
  cols: 1,
  lang: "en",
  region: "US",
  font: none,
  fontsize: 11pt,
  title-size: 1.5em,
  subtitle-size: 1.25em,
  heading-family: none,
  heading-weight: "bold",
  heading-style: "normal",
  heading-color: black,
  heading-line-height: 0.65em,
  mathfont: none,
  codefont: none,
  linestretch: 1,
  sectionnumbering: none,
  linkcolor: none,
  citecolor: none,
  filecolor: none,
  toc: false,
  toc_title: none,
  toc_depth: none,
  toc_indent: 1.5em,
  lof: false,
  lof-title: none,
  lot: false,
  lot-title: none,
  doc,
) = {
  // Set document metadata for PDF accessibility
  set document(title: title, keywords: keywords)
  set document(
    author: authors.map(author => content-to-string(author.name)).join(", ", last: " & "),
  ) if authors != none and authors != ()
  set par(
    justify: true,
    leading: linestretch * 0.65em
  )
  set text(lang: lang,
           region: region,
           size: fontsize)
  set text(font: font) if font != none
  show math.equation: set text(font: mathfont) if mathfont != none
  show raw: set text(font: codefont) if codefont != none

  set heading(numbering: sectionnumbering)

  show link: set text(fill: rgb(content-to-string(linkcolor))) if linkcolor != none
  show ref: set text(fill: rgb(content-to-string(citecolor))) if citecolor != none
  show link: this => {
    if filecolor != none and type(this.dest) == label {
      text(this, fill: rgb(content-to-string(filecolor)))
    } else {
      text(this)
    }
   }

  let has-title-block = title != none or (authors != none and authors != ()) or date != none or abstract != none
  if has-title-block {
    place(
      top,
      float: true,
      scope: "parent",
      clearance: 4mm,
      block(below: 1em, width: 100%)[

        #if title != none {
          align(center, block(inset: 2em)[
            #set par(leading: heading-line-height) if heading-line-height != none
            #set text(font: heading-family) if heading-family != none
            #set text(weight: heading-weight)
            #set text(style: heading-style) if heading-style != "normal"
            #set text(fill: heading-color) if heading-color != black

            #text(size: title-size)[#title #if thanks != none {
              footnote(thanks, numbering: "*")
              counter(footnote).update(n => n - 1)
            }]
            #(if subtitle != none {
              parbreak()
              text(size: subtitle-size)[#subtitle]
            })
          ])
        }

        #if authors != none and authors != () {
          let count = authors.len()
          let ncols = calc.min(count, 3)
          grid(
            columns: (1fr,) * ncols,
            row-gutter: 1.5em,
            ..authors.map(author =>
                align(center)[
                  #author.name \
                  #author.affiliation \
                  #author.email
                ]
            )
          )
        }

        #if date != none {
          align(center)[#block(inset: 1em)[
            #date
          ]]
        }

        #if abstract != none {
          block(inset: 2em)[
          #text(weight: "semibold")[#abstract-title] #h(1em) #abstract
          ]
        }
      ]
    )
  }

  if toc {
    let title = if toc_title == none {
      auto
    } else {
      toc_title
    }
    block(above: 0em, below: 2em)[
    #outline(
      title: title,
      depth: toc_depth,
      indent: toc_indent
    );
    ]
  }

  if lof {
    block(above: 0em, below: 2em)[
    #outline(title: lof-title, target: figure.where(kind: "quarto-float-fig"));
    ]
  }

  if lot {
    block(above: 0em, below: 2em)[
    #outline(title: lot-title, target: figure.where(kind: "quarto-float-tbl"));
    ]
  }

  doc
}

#set table(
  inset: 6pt,
  stroke: none
)
#import "@preview/fontawesome:0.5.0": *
#let brand-color = (:)
#let brand-color-background = (:)
#let brand-logo = (:)

#set page(
  paper: "a4",
  margin: (x: 2.2cm,y: 2.1cm,),
  numbering: "1",
  columns: 1,
)

#show: doc => article(
  title: [Détection de transactions frauduleuses],
  subtitle: [Analyse exploratoire, structuration des données et modélisation prédictive],
  authors: (
    ( name: [AROCENA Thomas],
      affiliation: [],
      email: [] ),
    ( name: [BERTOZZO Thomas],
      affiliation: [],
      email: [] ),
    ),
  date: [2026-12-20],
  lang: "fr",
  font: ("Libertinus Serif",),
  fontsize: 10.5pt,
  heading-family: ("Libertinus Serif",),
  toc: true,
  toc_title: [Table des matières],
  toc_depth: 2,
  doc,
)

= Résumé
<résumé>
Ce travail porte sur la détection de transactions frauduleuses à partir du jeu de données #emph[IEEE-CIS Fraud Detection], diffusé dans le cadre d'une compétition Kaggle. L'objectif est d'étudier la structure des données et d'évaluer plusieurs approches de classification dans un contexte fortement déséquilibré.

L'étude suit quatre étapes. Une analyse exploratoire décrit les tables transactionnelles et d'identité, les variables disponibles, les valeurs manquantes et la distribution de la variable cible. Une seconde étape examine la possibilité de rapprocher les transactions susceptibles d'être associées à un même porteur de carte, au moyen de clés construites à partir des variables d'identification disponibles. Une analyse en composantes principales (ACP) explore ensuite la structure multivariée des variables numériques. Enfin, trois modèles sont comparés : une régression logistique pénalisée, une régression logistique enrichie par une ACP ciblée avec splines, et une forêt aléatoire.

Les résultats de comparaison montrent que la forêt aléatoire obtient les meilleures performances de classement sur le jeu de test commun, avec une ROC-AUC de 0,8949 et une PR-AUC de 0,5719. L'interprétation doit toutefois tenir compte du déséquilibre de la cible et du fait que les modèles ont été ajustés sur un échantillon stratifié représentant 20 % des transactions d'entraînement.

#strong[Mots-clés :] détection de fraude, classification binaire, données déséquilibrées, valeurs manquantes, ACP, régression logistique pénalisée, forêt aléatoire.

= 0. Introduction
<introduction>
#block[
#callout(
body: 
[
Ce travail a été réalisé avec #strong[un recours important à ChatGPT] (version gratuite). Notre démarche a été dans un premier temps d'explorer les données et de faire les modèles entièrement à la main. Ensuite nous avons utilisé ChatGPT pour optimiser le code, générer des visualisations et approfondir les analyses. La majorité des codes disponibles sur le site ainsi que les visualisations et commentaires ont été générés par ChatGPT. Cependant la structure du projet, les choix des packages et framework et des modèles ont été réalisés par nous-mêmes en amont.

Voici le lien des conversations : #link("https://chatgpt.com/g/g-p-6b1feff200dc8191959cfe2390102447-analyse-de-donnees-de-fraude/project")[Projet ChatGPT]

Nous n'avons pas eu recours à ChatGPT pour les précédents TDs donc nous avons jugé pertinent de l'utiliser ici pour voir ce que ça pourrait apporter. Au final, beaucoup de "slop", des documents extrèmement verbeux et une perte de contrôle très rapide sur les codes car une fois que l'on a délégué une partie, le reste suit.

]
, 
title: 
[
Usage de ChatGPT dans ce projet
]
, 
background_color: 
rgb("#f7dddc")
, 
icon_color: 
rgb("#CC1914")
, 
icon: 
fa-exclamation()
, 
body_background_color: 
white
)
]
La détection de transactions frauduleuses constitue un problème de classification supervisée particulier. Les observations frauduleuses sont rares au regard des transactions légitimes, alors que les conséquences d'une fraude manquée peuvent être importantes. Un modèle performant ne doit donc pas seulement bien classer la majorité des transactions : il doit également parvenir à identifier une part pertinente des fraudes, sans produire un volume excessif de fausses alertes.

Le jeu de données #emph[IEEE-CIS Fraud Detection] rassemble des informations transactionnelles et des informations relatives à l'identité ou à l'environnement de la transaction. Il comporte un grand nombre de variables, dont plusieurs sont anonymisées, et une proportion importante de valeurs manquantes. Ces caractéristiques rendent nécessaire un travail préalable de description, de préparation et de choix méthodologiques.

La question étudiée est la suivante : #strong[dans quelle mesure les informations transactionnelles et les méthodes de classification permettent-elles de distinguer les transactions frauduleuses des transactions légitimes ?]

Le travail est organisé autour de trois objectifs :

- décrire les données et identifier leurs principales difficultés statistiques \;
- étudier la structure des variables et la possibilité de rapprocher plusieurs transactions \;
- comparer plusieurs méthodes prédictives sur un protocole d'évaluation commun.

Le présent document synthétise les choix et résultats principaux. Les traitements détaillés, le code R et les visualisations complémentaires sont présentés dans les notebooks Quarto associés au projet.

= 1. Données et préparation
<données-et-préparation>
== 1.1. Sources et structure
<sources-et-structure>
Les données proviennent de la compétition Kaggle #emph[IEEE-CIS Fraud Detection] @ieee_cis_fraud_detection. Le jeu d'entraînement est réparti dans deux tables : #NormalTok("train_transaction");, qui décrit les transactions, et #NormalTok("train_identity");, qui rassemble des informations complémentaires relatives à certaines transactions.

La table transactionnelle contient #strong[590 540 observations et 394 variables], dont la variable cible #NormalTok("isFraud");. La table identité contient #strong[144 233 observations et 41 variables]. La première table est donc nettement plus volumineuse que la seconde. La jointure est réalisée à partir de #NormalTok("TransactionID");, en conservant l'ensemble des transactions au moyen d'une jointure gauche.

Les variables transactionnelles couvrent notamment le montant, des informations relatives au moyen de paiement, des domaines de messagerie, des caractéristiques temporelles et de nombreuses variables anonymisées. Les variables de la table identité décrivent entre autres le type d'appareil et certaines caractéristiques du navigateur ou de l'environnement.

Les variables numériques ne correspondent pas toutes à des mesures quantitatives continues. Certaines sont des codes ou des identifiants catégoriels \; leur nature doit donc être examinée avant toute transformation ou interprétation statistique.

== 1.2. Une cible fortement déséquilibrée
<une-cible-fortement-déséquilibrée>
La variable #NormalTok("isFraud"); indique si une transaction est frauduleuse. Sa distribution est présentée dans le tableau #ref(<tbl-cible>, supplement: [Table]).

#figure([
#table(
  columns: 3,
  align: (left,right,right,),
  table.header([Classe], [Effectif], [Proportion],),
  table.hline(),
  [Transaction légitime (0)], [569 877], [96,50 %],
  [Transaction frauduleuse (1)], [20 663], [3,50 %],
  [#strong[Total]], [#strong[590 540]], [#strong[100 %]],
)
], caption: figure.caption(
position: top, 
[
Distribution de la variable cible
]), 
kind: "quarto-float-tbl", 
supplement: "Table", 
)
<tbl-cible>


La classe frauduleuse représente environ 3,5 % des observations, soit près d'une fraude pour 27,6 transactions légitimes. Ce déséquilibre a une conséquence directe sur l'évaluation : un classifieur prédisant systématiquement la classe majoritaire obtiendrait une accuracy élevée, tout en étant incapable de détecter la moindre fraude.

L'accuracy ne peut donc pas constituer le seul critère de comparaison. La sensibilité, qui mesure la proportion de fraudes détectées, la précision, qui mesure la part de fraudes parmi les alertes, ainsi que les courbes ROC et précision-rappel sont également considérées.

== 1.3. Valeurs manquantes
<valeurs-manquantes>
Les données présentent une quantité importante de valeurs manquantes. Dans la table transactionnelle, le taux moyen de cellules manquantes est de #strong[41,07 %]. Dans la table identité, il atteint #strong[35,58 %]. Ces taux moyens masquent toutefois une forte hétérogénéité entre les variables : certaines sont presque complètes, tandis que d'autres ne sont renseignées que pour une fraction des transactions.

Les valeurs manquantes ne sont pas supprimées globalement lors de l'analyse exploratoire. Leur présence peut être informative, notamment lorsque la disponibilité d'une information dépend du type de transaction ou de son contexte. Les traitements de valeurs manquantes sont ensuite intégrés aux recettes de prétraitement propres aux modèles.

La comparaison descriptive des valeurs manquantes selon la classe permet d'examiner si certaines informations sont plus fréquemment absentes pour les transactions frauduleuses. Elle ne suffit cependant pas à identifier le mécanisme de non-réponse : les données disponibles ne permettent pas, à elles seules, de conclure à un mécanisme MCAR, MAR ou MNAR.

== 1.4. Premiers constats exploratoires
<premiers-constats-exploratoires>
L'analyse univariée porte notamment sur le montant #NormalTok("TransactionAmt"); et sur plusieurs variables catégorielles associées au moyen de paiement et aux domaines de messagerie. Le montant médian est de 68,50 pour les transactions légitimes et de 75,00 pour les transactions frauduleuses. Les distributions restent néanmoins dispersées et se recouvrent : le montant seul ne permet donc pas de séparer les deux classes.

L'analyse bivariée examine les différences de distributions et les taux de fraude selon différentes modalités. Ces résultats sont descriptifs \; ils ne doivent pas être interprétés comme des relations causales. Une première exploration temporelle est également menée à partir de #NormalTok("TransactionDT");, sans utiliser cette variable comme prédicteur dans les modèles présentés plus loin.

= 2. Rapprochement des transactions et reconstruction de groupes
<rapprochement-des-transactions-et-reconstruction-de-groupes>
== 2.1. Objectif et principe
<objectif-et-principe>
Le jeu de données ne fournit pas d'identifiant client directement exploitable. Il est néanmoins possible d'étudier si certaines transactions peuvent être rapprochées à partir de caractéristiques communes liées à la carte et au domaine de messagerie.

Cette étape vise à construire des #strong[groupes de transactions susceptibles d'être associés à un même porteur], et non à retrouver une identité réelle. Les variables #NormalTok("card1"); à #NormalTok("card6"); et #NormalTok("P_emaildomain"); sont mobilisées pour définir plusieurs clés de rapprochement exact. Deux transactions appartiennent au même groupe lorsque toutes les composantes renseignées de la clé considérée sont identiques.

La variable cible #NormalTok("isFraud"); n'intervient jamais dans la construction des groupes. Cette précaution évite d'utiliser l'information à prédire dans une étape de structuration des observations.

== 2.2. Comparaison de plusieurs clés
<comparaison-de-plusieurs-clés>
Cinq stratégies sont comparées, de la plus simple à la plus détaillée :

- #strong[K1] : #NormalTok("card1"); \;
- #strong[K2] : #NormalTok("card1"); et #NormalTok("card2"); \;
- #strong[K3] : #NormalTok("card1");, #NormalTok("card2");, #NormalTok("card3");, #NormalTok("card5"); et #NormalTok("card6"); \;
- #strong[K4] : K3 complétée par #NormalTok("card4"); \;
- #strong[K5] : K4 complétée par #NormalTok("P_emaildomain");.

Le tableau #ref(<tbl-cles>, supplement: [Table]) présente les principaux indicateurs obtenus.

#figure([
#table(
  columns: (20%, 20%, 20%, 20%, 20%),
  align: (left,right,right,right,right,),
  table.header([Clé], [Nombre de groupes], [Couverture], [Transactions reliées], [Taille médiane],),
  table.hline(),
  [K1], [13 553], [100,0 %], [99,4 %], [919],
  [K2], [22 423], [98,5 %], [97,9 %], [872],
  [K3], [24 731], [98,1 %], [97,5 %], [802],
  [K4], [24 733], [98,1 %], [97,5 %], [802],
  [K5], [142 063], [82,4 %], [79,7 %], [64],
)
], caption: figure.caption(
position: top, 
[
Comparaison des stratégies de rapprochement
]), 
kind: "quarto-float-tbl", 
supplement: "Table", 
)
<tbl-cles>


La couverture correspond à la proportion de transactions pour lesquelles toutes les composantes de la clé sont renseignées. Elle ne mesure pas la qualité de l'identification. L'ajout de variables subdivise généralement les groupes et peut réduire la couverture lorsque les nouvelles composantes comportent des valeurs manquantes.

L'ajout de #NormalTok("card4"); entre K3 et K4 modifie très peu la partition : le nombre de groupes ne progresse que de deux. À l'inverse, l'ajout du domaine de messagerie dans K5 entraîne une forte augmentation du nombre de groupes, une diminution de la taille médiane et une baisse de la couverture. Ce résultat illustre la sensibilité de la reconstruction au choix des composantes de la clé.

La stratégie K4 constitue un compromis intéressant dans cette comparaison : elle conserve une couverture élevée tout en mobilisant plusieurs attributs de carte. Elle doit toutefois être considérée comme une définition opérationnelle de groupes, et non comme une vérité sur l'identité des clients.

== 2.3. Limites et prolongements
<limites-et-prolongements>
Un groupe de plusieurs transactions ne garantit pas qu'elles proviennent du même individu. Des porteurs différents peuvent partager certaines caractéristiques, tandis qu'un même porteur peut apparaître sous plusieurs configurations de paiement ou d'environnement.

La reconstruction doit donc être interprétée comme un rapprochement probabiliste ou heuristique, fondé sur des identifiants indirects. Une suite naturelle de ce travail serait de construire des variables comportementales historiques au niveau des groupes. Pour éviter toute fuite d'information, ces variables devraient être calculées uniquement à partir des transactions antérieures à la transaction étudiée.

= 3. Analyse en composantes principales
<analyse-en-composantes-principales>
== 3.1. Objectif et prétraitement
<objectif-et-prétraitement>
L'ACP est utilisée comme méthode exploratoire non supervisée afin de résumer la variabilité des variables numériques et d'étudier leur structure de corrélation. La variable cible #NormalTok("isFraud"); n'intervient pas dans le calcul des composantes \; elle est uniquement utilisée a posteriori pour colorer la projection des individus et examiner la répartition des deux classes dans le plan factoriel.

Après exclusion de la cible et des identifiants, la matrice initiale comporte #strong[401 variables numériques]. Parmi celles-ci, 384 contiennent au moins une valeur manquante. Le nombre total de cellules manquantes dans cette matrice est de 104 178 894.

Les variables sont centrées et réduites afin de rendre leurs échelles comparables. Les valeurs manquantes sont imputées par la médiane de chaque variable et les variables sans variance sont retirées. L'ACP est calculée sur une approximation tronquée, afin de limiter le coût mémoire et le temps de calcul.

== 3.2. Lecture des axes factoriels
<lecture-des-axes-factoriels>
L'interprétation de l'ACP repose sur trois éléments complémentaires : la part de variance expliquée par les composantes, la projection des individus et les contributions ou corrélations des variables avec les axes.

L'éboulis des valeurs propres permet d'évaluer la quantité d'information résumée par les premières composantes. Le cercle des corrélations renseigne sur les relations entre variables dans le plan factoriel. Enfin, la projection des individus, colorée selon #NormalTok("isFraud");, permet d'examiner si les transactions frauduleuses occupent des régions particulières de l'espace factoriel.

L'ACP reste une méthode de description globale. Une séparation visuelle limitée entre les classes ne signifie pas qu'aucune structure prédictive n'existe, notamment si les relations sont non linéaires ou reposent sur des interactions entre variables. Inversement, une séparation apparente dans un plan factoriel ne constitue pas une évaluation de performance prédictive.

= 4. Modélisation prédictive
<modélisation-prédictive>
== 4.1. Protocole expérimental commun
<protocole-expérimental-commun>
Trois approches de classification sont comparées au niveau transactionnel. Pour limiter les contraintes de mémoire, les modèles sont ajustés sur un #strong[échantillon stratifié de 20 %] des transactions. Le même échantillon et la même graine aléatoire (#NormalTok("12112026");) sont utilisés dans les trois notebooks.

Cet échantillon est divisé en trois parties : 60 % pour l'apprentissage, 15 % pour la validation et 25 % pour le test. La stratification vise à préserver les proportions de classes dans chaque sous-échantillon. Les modèles finaux sont réajustés sur l'ensemble apprentissage-validation, puis évalués sur le même jeu de test.

Les variables #NormalTok("TransactionID"); et #NormalTok("TransactionDT"); sont exclues des prédicteurs. Les étapes de préparation sont intégrées aux recettes de modélisation afin que les transformations soient appliquées de manière cohérente. Les valeurs manquantes numériques sont imputées par la médiane et les variables catégorielles sont préparées puis encodées.

Le jeu de test commun comporte #strong[29 527 transactions], dont #strong[1 038 fraudes], soit une prévalence de 3,52 %. Les métriques des trois modèles sont donc calculées sur les mêmes observations, ce qui rend leur comparaison directe.

Il convient de souligner que les performances obtenues décrivent des modèles entraînés sur un échantillon de 20 % des données d'entraînement. Elles ne permettent pas de conclure sur les performances qu'auraient nécessairement obtenues les mêmes méthodes après apprentissage sur la totalité du jeu.

== 4.2. Régression logistique pénalisée
<régression-logistique-pénalisée>
La première approche est une régression logistique pénalisée de type Elastic Net. Elle permet de traiter un grand nombre de variables explicatives et de limiter les difficultés liées à la colinéarité. Les variables catégorielles sont encodées dans une matrice creuse, tandis que les valeurs numériques manquantes sont imputées par la médiane.

Le réglage des hyperparamètres est volontairement limité afin de maîtriser le coût de calcul. Le modèle final est évalué sur le jeu de test commun. Cette approche constitue un point de comparaison interprétable et relativement classique pour un problème de classification binaire.

== 4.3. Régression logistique avec ACP ciblée et splines
<régression-logistique-avec-acp-ciblée-et-splines>
La deuxième approche conserve une régression logistique pénalisée, mais modifie le prétraitement. Une ACP ciblée est appliquée aux variables anonymisées #NormalTok("V1"); à #NormalTok("V339");. Le montant de transaction est transformé par $log\(1 + upright("TransactionAmt")\)$, puis représenté au moyen d'une spline naturelle afin de prendre en compte une relation potentiellement non linéaire avec le logit.

Cette approche cherche à réduire la dimension d'un ensemble de variables anonymisées tout en autorisant une forme plus flexible de l'effet du montant. Elle permet d'évaluer si ces transformations améliorent le classement par rapport à la régression logistique pénalisée appliquée aux variables transactionnelles préparées.

== 4.4. Forêt aléatoire
<forêt-aléatoire>
La troisième approche est une forêt aléatoire, ajustée avec le moteur #NormalTok("ranger");. Le modèle utilise 200 arbres dans le code exécuté. Les hyperparamètres #NormalTok("mtry"); et #NormalTok("min_n"); sont explorés sur une grille limitée.

Contrairement à la régression logistique, la forêt aléatoire ne nécessite pas de standardisation des variables numériques. Les valeurs manquantes sont imputées et les variables catégorielles sont préparées puis encodées.

Une importance des variables fondée sur la diminution d'impureté est également calculée. Cette mesure est exploratoire : elle n'indique pas un effet causal et peut favoriser les variables continues ou celles qui comportent de nombreuses modalités.

= 5. Comparaison des modèles
<comparaison-des-modèles>
== 5.1. Performances de classement
<performances-de-classement>
Deux métriques sont privilégiées pour comparer les probabilités prédites : la ROC-AUC et la PR-AUC. La ROC-AUC mesure la capacité du modèle à attribuer en moyenne un score plus élevé aux transactions frauduleuses qu'aux transactions légitimes. La PR-AUC résume le compromis entre précision et sensibilité et est particulièrement pertinente lorsque la classe positive est rare.

#figure([
#table(
  columns: 3,
  align: (left,right,right,),
  table.header([Modèle], [ROC-AUC], [PR-AUC],),
  table.hline(),
  [#strong[Random Forest]], [#strong[0,8949]], [#strong[0,5719]],
  [Régression logistique pénalisée], [0,8585], [0,4465],
  [Logistique ACP + splines], [0,8398], [0,4005],
)
], caption: figure.caption(
position: top, 
[
Performances de classement sur le jeu de test commun
]), 
kind: "quarto-float-tbl", 
supplement: "Table", 
)
<tbl-ranking>


La forêt aléatoire obtient le meilleur résultat sur les deux métriques. Son avantage est particulièrement visible sur la PR-AUC : elle améliore le score de 0,1254 par rapport à la régression logistique pénalisée. La régression logistique pénalisée arrive en deuxième position, devant la variante combinant ACP ciblée et splines.

Ces résultats suggèrent que la forêt aléatoire parvient mieux à exploiter les relations présentes dans les variables préparées. Ils ne permettent cependant pas d'attribuer cette amélioration à une variable ou à un mécanisme particulier.

#figure([
#box(image("rapport_files/figure-typst/fig-comparaison-modeles-1.svg", width: 95.0%))
], caption: figure.caption(
position: bottom, 
[
Comparaison des performances de classement des trois modèles.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-comparaison-modeles>


La ROC-AUC et la PR-AUC évaluent le classement des transactions à partir des probabilités, indépendamment d'un seuil de décision. La PR-AUC est particulièrement informative dans notre contexte, où les fraudes représentent une faible proportion des observations.

#figure([
#box(image("rapport_files/figure-typst/fig-courbes-roc-1.svg", width: 80.0%))
], caption: figure.caption(
position: bottom, 
[
Courbes ROC des trois modèles sur le jeu de test commun.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-courbes-roc>


La courbe ROC représente la sensibilité en fonction du taux de faux positifs pour l'ensemble des seuils possibles. Une courbe davantage située vers le coin supérieur gauche traduit une meilleure capacité de discrimination.

#figure([
#box(image("rapport_files/figure-typst/fig-courbes-pr-1.svg", width: 80.0%))
], caption: figure.caption(
position: bottom, 
[
Courbes précision-rappel des trois modèles sur le jeu de test commun.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-courbes-pr>


La courbe précision-rappel met l'accent sur la capacité à détecter les fraudes et sur la fiabilité des alertes. Elle complète la courbe ROC en rendant plus visible le compromis pertinent pour une classe positive rare.

== 5.2. Résultats à seuil fixe
<résultats-à-seuil-fixe>
Les métriques précédentes évaluent le classement des observations sans fixer de seuil de décision. Pour compléter l'analyse, les prédictions sont également examinées au seuil conventionnel de 0,5.

#figure([
#table(
  columns: (20%, 20%, 20%, 20%, 20%),
  align: (left,right,right,right,right,),
  table.header([Modèle], [Accuracy], [Sensibilité], [Spécificité], [Précision],),
  table.hline(),
  [Régression logistique pénalisée], [0,9715], [0,2688], [0,9971], [0,7729],
  [Logistique ACP + splines], [0,9705], [0,2177], [0,9979], [0,7902],
  [#strong[Random Forest]], [#strong[0,9747]], [#strong[0,3285]], [#strong[0,9982]], [#strong[0,8721]],
)
], caption: figure.caption(
position: top, 
[
Métriques au seuil de 0,5 sur le jeu de test
]), 
kind: "quarto-float-tbl", 
supplement: "Table", 
)
<tbl-seuil>


Au seuil de 0,5, la forêt aléatoire présente également la meilleure sensibilité et la meilleure précision. Elle détecte environ 32,9 % des fraudes du jeu de test, avec une précision de 87,2 %. Cela signifie qu'une proportion importante des fraudes reste non détectée à ce seuil, même si les alertes émises sont majoritairement correctes.

Le seuil de 0,5 est conventionnel et ne correspond pas nécessairement au meilleur compromis opérationnel. Dans un contexte réel, son choix dépendrait notamment du coût des fraudes non détectées, du coût d'investigation des alertes et de la capacité de traitement disponible. Une étude de seuils et une calibration des probabilités constitueraient donc des prolongements pertinents.

== 5.3. Discussion méthodologique
<discussion-méthodologique>
La comparaison met en évidence un avantage de la forêt aléatoire dans le protocole retenu. La régression logistique pénalisée fournit néanmoins une référence utile, tandis que l'ajout d'une ACP ciblée et de splines n'améliore pas les résultats observés ici.

Plusieurs limites doivent être prises en compte. Premièrement, les modèles sont entraînés sur un échantillon de 20 % des données pour des raisons de coût mémoire \; les résultats ne sont donc pas directement assimilables à ceux d'un apprentissage sur la totalité des transactions. Deuxièmement, les données comportent de nombreuses valeurs manquantes, dont le mécanisme n'est pas entièrement identifié. Troisièmement, la reconstruction des groupes repose sur des identifiants indirects et ne garantit pas l'identité réelle des porteurs. Enfin, les performances sont évaluées sur un découpage aléatoire du jeu d'entraînement et ne mesurent pas nécessairement la robustesse du modèle à une évolution temporelle des comportements frauduleux.

= 6. Conclusion
<conclusion>
Ce travail a étudié la détection de transactions frauduleuses à partir du jeu de données IEEE-CIS. L'analyse exploratoire a mis en évidence un jeu de grande dimension, un déséquilibre marqué de la cible et une proportion importante de valeurs manquantes. Ces caractéristiques imposent une préparation attentive des variables et une évaluation adaptée à la rareté de la classe frauduleuse.

L'étude de reconstruction de groupes a montré que les rapprochements dépendent fortement de la clé retenue. La clé K4, fondée sur les attributs de carte, conserve une couverture élevée, tandis que l'ajout du domaine de messagerie entraîne une fragmentation importante des groupes et une diminution de la couverture. Ces groupes doivent être interprétés comme des rapprochements de transactions, et non comme des identifiants clients certains.

L'ACP a permis d'explorer la structure multivariée des variables numériques, sans utiliser la cible dans le calcul des composantes. Enfin, la comparaison des trois modèles a donné l'avantage à la forêt aléatoire, qui obtient une ROC-AUC de 0,8949 et une PR-AUC de 0,5719 sur le jeu de test commun.

Ces résultats restent à replacer dans leur cadre expérimental : les modèles ont été ajustés sur un échantillon stratifié de 20 % des transactions. Plusieurs prolongements sont envisageables : entraîner les modèles sur davantage de données si les ressources le permettent, étudier la calibration des probabilités, optimiser le seuil de décision selon un coût métier, et construire des variables comportementales historiques à partir des groupes de transactions en respectant strictement l'ordre temporel.

= Références
<références>
La source principale des données est la compétition #emph[IEEE-CIS Fraud Detection] hébergée sur Kaggle. Les notebooks du projet documentent les étapes de préparation, d'exploration et de modélisation.

= Annexes
<annexes>
Tous les notebooks Quarto associés au projet sont disponibles sur le site :

#link("https://thomas-arocena.github.io/fraud_detection_prediction/")[-\> Page du projet]

Ils contiennent le code R, les visualisations et les analyses complémentaires.

#bibliography(("references.bib"))

