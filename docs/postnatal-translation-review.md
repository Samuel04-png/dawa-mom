# DawaMom postnatal strings: native-speaker review

New Phase 1 copy for baby mode. It renders through DawaMom's existing localisation
(`Text` from `lib/localization/dawa_localized_material.dart` and `context.tr`), so
Nyanja, Bemba, Tonga and Lozi users currently see **English** for these strings.
Clinical wording was deliberately **not** machine-translated: the catalog itself
says clinical copy must be reviewed by qualified native-language reviewers.

**12 Dec 2026: Nyanja and Bemba columns are machine-drafted and need
native-speaker review.** They are not in the app yet, so mothers still see
English. Clinical wording (danger signs, feeding, ORS/zinc, growth terms)
must be checked by a qualified reviewer word for word. Tonga and Lozi are
left empty on purpose: I'm not confident enough in those languages to draft
health instructions, so they need a translator to start from the English.
Rows marked n/a are code text picked up by the string scan.

When translations are approved, add each row to `DawaTranslations._messages`
in `lib/localization/dawa_localizations.dart` (English: [Nyanja, Bemba, Tonga, Lozi]).
Strings containing `$…` are templates; translate the fixed words around the values.

| English | Nyanja | Bemba | Tonga | Lozi |
| --- | --- | --- | --- | --- |
| Your baby’s details could not be saved. Check your connection and try again. | Zambiri za mwana wanu sizinasungidwe. Onani intaneti yanu ndipo yesaninso. | Ifyalembwa pa mwana wenu tafyasungilwe. Moneni intaneti yenu no kweshako na kabili. |  |  |
| Enter your baby’s name. | Lembani dzina la mwana wanu. | Lembeni ishina lya mwana wenu. |  |  |
| Use a shorter name. | Gwiritsani ntchito dzina lalifupi. | Bomfyeni ishina ilyipi. |  |  |
| Choose your baby’s sex. | Sankhani ngati mwana ndi wamkazi kapena wamwamuna. | Saleni nga mwana mwanakashi nangu mwaume. |  |  |
| Enter the date of birth. | Lembani tsiku lobadwa. | Lembeni ubushiku bwa kufyalwa. |  |  |
| Date of birth cannot be in the future. | Tsiku lobadwa silingakhale la m'tsogolo. | Ubushiku bwa kufyalwa tabwingaba ubwa ku ntanshi. |  |  |
| Baby mode follows children under 5 years. | Gawo la mwana limatsata ana osapitirira zaka 5. | Ifya mwana filakonka abana abashilafika imyaka 5. |  |  |
| Birth weight must be between 0.3 and 7 kg. | Kulemera pobadwa kuyenera kukhala pakati pa 0.3 ndi 7 kg. | Ubufiko pa kufyalwa bufwile ukuba pakati ka 0.3 na 7 kg. |  |  |
| Birth length must be between 20 and 65 cm. | Kutalika pobadwa kuyenera kukhala pakati pa 20 ndi 65 cm. | Ubutali pa kufyalwa bufwile ukuba pakati ka 20 na 65 cm. |  |  |
| Not born yet | Sanabadwe | Tafyalwa |  |  |
| 1 day | Tsiku 1 | Ubushiku 1 |  |  |
| $ageDays days | Masiku $ageDays | Inshiku $ageDays |  |  |
| 1 week | Sabata 1 | Umulungu 1 |  |  |
| $weeks weeks | Masabata $weeks | Imilungu $weeks |  |  |
| $months months | Miyezi $months | Imyeshi $months |  |  |
| 1 year | Chaka 1 | Umwaka 1 |  |  |
| $years years | Zaka $years | Imyaka $years |  |  |
| Baby | Mwana | Umwana |  |  |
| At birth | Pobadwa | Pa kufyalwa |  |  |
| 1 month | Mwezi 1 | Umweshi 1 |  |  |
| dart:convert | n/a (code, not shown to users) | n/a | n/a | n/a |
| dart:math | n/a (code, not shown to users) | n/a | n/a | n/a |
| Severely underweight | Wochepa thupi kwambiri | Uwanaka sana mu bufiko |  |  |
| Underweight | Wochepa thupi | Uwanaka mu bufiko |  |  |
| Severely stunted | Wamfupi kwambiri pa msinkhu wake | Uwaipipa sana ku myaka yakwe |  |  |
| Stunted | Wamfupi pa msinkhu wake | Uwaipipa ku myaka yakwe |  |  |
| Severely wasted | Wowonda kwambiri pa kutalika kwake | Uwaonda sana ku butali bwakwe |  |  |
| Wasted | Wowonda pa kutalika kwake | Uwaonda ku butali bwakwe |  |  |
| Your baby | Mwana wanu | Umwana wenu |  |  |
| Vaccines and growth recorded by your clinic. | Katemera ndi kukula zolembedwa ndi chipatala chanu. | Inshindano no kukula ifyalembwa ku kiliniki yenu. |  |  |
| Vaccination card | Khadi la katemera | Akalata ka nshindano |  |  |
| All routine vaccines recorded | Katemera onse a nthawi zonse alembedwa | Inshindano shonse isha lyonse shalembwa |  |  |
| Birth details | Zambiri za kubadwa | Ifya pa kufyalwa |  |  |
| Correct the name, date or birth weight you entered | Konzani dzina, tsiku kapena kulemera pobadwa kumene munalemba | Lungikeni ishina, ubushiku nangu ubufiko pa kufyalwa ifyo mwalembele |  |  |
| Add another child | Onjezani mwana wina | Lundeni umwana umbi |  |  |
| Follow each child under five on one card | Tsatirani mwana aliyense wosapitirira zaka zisanu pa khadi limodzi | Konkeni umwana onse uushilafika imyaka isano pa kalata kamo |  |  |
| Book a clinic visit | Pangani nthawi yokacheza ku chipatala | Ipusheni inshita ya kuya ku kiliniki |  |  |
| Vaccines and growth checks are recorded at the clinic | Katemera ndi kuyeza kukula zimalembedwa ku chipatala | Inshindano no kupima ukukula filembwa ku kiliniki |  |  |
| Five years and older | Zaka zisanu kupita m'tsogolo | Imyaka isano no kucila |  |  |
| Born $born | Anabadwa $born | Afyelwe $born |  |  |
| Born $born · $weight | Anabadwa $born · $weight | Afyelwe $born · $weight |  |  |
| Vaccine schedule unavailable | Ndondomeko ya katemera sikupezeka | Ubutantiko bwa nshindano tabulemoneka |  |  |
| Pull down to refresh, or ask your clinic for the card. | Kokerani pansi kuti musinthe, kapena funsani chipatala chanu khadi. | Kululeni pe samba pa kupwilikisha, nangu ipusheni kiliniki yenu akalata. |  |  |
| Schedule complete | Ndondomeko yatha | Ubutantiko bwapwa |  |  |
| All routine vaccines are recorded. Keep going to growth checks at your clinic. | Katemera onse a nthawi zonse alembedwa. Pitirizani kupita kukayezetsa kukula ku chipatala chanu. | Inshindano shonse isha lyonse shalembwa. Twalilileni ukuya ku kupima ukukula ku kiliniki yenu. |  |  |
| 1 vaccine is past its date | Katemera 1 wadutsa tsiku lake | Inshindano 1 yapita ubushiku bwayo |  |  |
| It is not too late. Visit your clinic when you can and take your baby’s card. | Sinachedwe. Pitani ku chipatala chanu mukatha ndipo mutenge khadi la mwana wanu. | Tacilachelwa. Kabiyeni ku kiliniki yenu ilyo mwakwata inshita kabili sendeni akalata ka mwana wenu. |  |  |
| Vaccines due today | Katemera wa lero | Inshindano sha lelo |  |  |
| No vaccine schedule yet | Palibe ndondomeko ya katemera pakadali pano | Tapalipo ubutantiko bwa nshindano nomba |  |  |
| Check your connection, then pull down to refresh. | Onani intaneti yanu, kenako kokerani pansi kuti musinthe. | Moneni intaneti yenu, lyena kululeni pe samba pa kupwilikisha. |  |  |
| Given | Waperekedwa | Yapeelwe |  |  |
| Overdue | Wachedwa | Yachelwa |  |  |
| Due today | Lero | Lelo |  |  |
| Upcoming | Ukubwera | Ileisa |  |  |
| YOUR BABY | MWANA WANU | UMWANA WENU |  |  |
| Has your baby arrived? | Kodi mwana wanu wabadwa? | Bushe umwana wenu nafyalwa? |  |  |
| Add your baby’s birth details to start the vaccination card and growth chart. | Onjezani zambiri za kubadwa kwa mwana wanu kuti muyambe khadi la katemera ndi tchati cha kukula. | Lundeni ifya kufyalwa kwa mwana wenu pa kutendeka akalata ka nshindano ne cipande ca kukula. |  |  |
| Add baby’s details | Onjezani zambiri za mwana | Lundeni ifya mwana |  |  |
| Growth | Kukula | Ukukula |  |  |
| Measurements from clinic visits | Miyeso ya pa maulendo a ku chipatala | Ifipimo ukufuma ku kuya ku kiliniki |  |  |
| No measurements yet | Palibe miyeso pakadali pano | Tapalipo ifipimo nomba |  |  |
| Your clinic records weight and length at each visit. They will appear here. | Chipatala chanu chimalemba kulemera ndi kutalika paulendo uliwonse. Zidzaonekera pano. | Kiliniki yenu ilemba ubufiko no butali lyonse ilyo mwaya. Fikalamoneka pano. |  |  |
| The growth chart could not be shown. Your measurements are listed below. | Tchati cha kukula sichinawonetsedwe. Miyeso yanu yalembedwa pansipa. | Icipande ca kukula tacamoneke. Ifipimo fyenu fyalembwa pe samba. |  |  |
| Weight | Kulemera | Ubufiko |  |  |
| Length | Kutalika | Ubutali |  |  |
| No length recorded yet. | Palibe kutalika kolembedwa pakadali pano. | Tapalipo ubutali ubwalembwa nomba. |  |  |
| No weight recorded yet. | Palibe kulemera kolembedwa pakadali pano. | Tapalipo ubufiko ubwalembwa nomba. |  |  |
| Length chart compared with the WHO growth reference. | Tchati cha kutalika poyerekeza ndi muyezo wa kukula wa WHO. | Icipande ca butali icalinganishiwa ku cipimo ca kukula ca WHO. |  |  |
| Weight chart compared with the WHO growth reference. | Tchati cha kulemera poyerekeza ndi muyezo wa kukula wa WHO. | Icipande ca bufiko icalinganishiwa ku cipimo ca kukula ca WHO. |  |  |
| } (WHO Child Growth Standards). | n/a (code, not shown to users) | n/a | n/a | n/a |
| Growing well | Akukula bwino | Alekula bwino |  |  |
| The last check is within the expected range. Keep going to growth checks. | Kuyeza komaliza kuli m'malire oyembekezeka. Pitirizani kupita kukayezetsa kukula. | Ukupimwa kwa kulekelesha kuli mu mipaka iyo twalolela. Twalilileni ukuya ku kupima ukukula. |  |  |
| Below the expected range | Pansi pa malire oyembekezeka | Pe samba lya mipaka iyo twalolela |  |  |
| Talk to your health worker at your next visit about feeding and growth. | Kambiranani ndi wogwira ntchito ya zaumoyo paulendo wotsatira za kudyetsa ndi kukula. | Landeni no mubomfi wa bumi ilyo mukaya na kabili pa kulisha no kukula. |  |  |
| Well below the expected range | Pansi kwambiri pa malire oyembekezeka | Pe samba sana lya mipaka iyo twalolela |  |  |
| Please visit your health worker soon so they can check your baby’s growth with you. | Chonde pitani kwa wogwira ntchito ya zaumoyo posachedwa kuti akuthandizeni kuyeza kukula kwa mwana wanu. | Napapata kabiyeni ku mubomfi wa bumi bwangu pa kuti amone ukukula kwa mwana wenu pamo nenu. |  |  |
| Growth recorded | Kukula kwalembedwa | Ukukula kwalembwa |  |  |
| Your clinic will compare weight and length at the next visit. | Chipatala chanu chidzayerekeza kulemera ndi kutalika paulendo wotsatira. | Kiliniki yenu ikalinganya ubufiko no butali ilyo mukaya na kabili. |  |  |
| Date of birth | Tsiku lobadwa | Ubushiku bwa kufyalwa |  |  |
| Cancel | Letsani | Lekeni |  |  |
| Save | Sungani | Sungeni |  |  |
| Birth length must be a number in cm. | Kutalika pobadwa kuyenera kukhala nambala ya cm. | Ubutali pa kufyalwa bufwile ukuba inambala ya cm. |  |  |
| Your baby has arrived | Mwana wanu wabadwa | Umwana wenu nafyalwa |  |  |
| Correct the details you entered. | Konzani zambiri zimene munalemba. | Lungikeni ifyo mwalembele. |  |  |
| Add a few details to start the vaccination card and growth chart. | Onjezani zambiri zochepa kuti muyambe khadi la katemera ndi tchati cha kukula. | Lundeni ifinono pa kutendeka akalata ka nshindano ne cipande ca kukula. |  |  |
| Baby’s name | Dzina la mwana | Ishina lya mwana |  |  |
| Sex | Mwamuna kapena mkazi | Ubwaume nangu ubwanakashi |  |  |
| Girl | Wamkazi | Umwanakashi |  |  |
| Boy | Wamwamuna | Umwaume |  |  |
| Choose a date | Sankhani tsiku | Saleni ubushiku |  |  |
| Birth weight | Kulemera pobadwa | Ubufiko pa kufyalwa |  |  |
| Length (optional) | Kutalika (ngati mukufuna) | Ubutali (nga mulefwaya) |  |  |
| Place of birth (optional) | Malo obadwira (ngati mukufuna) | Uko afyalilwe (nga mulefwaya) |  |  |
| Save changes | Sungani zosintha | Sungeni ifyo mwalyalula |  |  |
| Start baby mode | Yambani gawo la mwana | Tendekeni ifya mwana |  |  |
| Your clinic records vaccines and growth. You can always see them here. | Chipatala chanu chimalemba katemera ndi kukula. Mukhoza kuziona pano nthawi zonse. | Kiliniki yenu ilemba inshindano no kukula. Kuti mwafimona pano inshita yonse. |  |  |
| Median | Pakatikati | Pakati |  |  |
| View baby | Onani mwana | Moneni umwana |  |  |
| 1 vaccine is past its date. Visit your clinic when you can. | Katemera 1 wadutsa tsiku lake. Pitani ku chipatala chanu mukatha. | Inshindano 1 yapita ubushiku bwayo. Kabiyeni ku kiliniki yenu ilyo mwakwata inshita. |  |  |
| All routine vaccines recorded. Keep up growth checks. | Katemera onse a nthawi zonse alembedwa. Pitirizani kuyezetsa kukula. | Inshindano shonse isha lyonse shalembwa. Twalilileni ukupima ukukula. |  |  |
| Open Track for the vaccination card. | Tsegulani Track kuti muone khadi la katemera. | Isuleni Track pa kumona akalata ka nshindano. |  |  |
| Vaccines due today: $doses. | Katemera wa lero: $doses. | Inshindano sha lelo: $doses. |  |  |
| Next vaccines tomorrow: $doses. | Katemera wotsatira mawa: $doses. | Inshindano shikonkapo mailo: $doses. |  |  |
| Next vaccines in $days days: $doses. | Katemera wotsatira m'masiku $days: $doses. | Inshindano shikonkapo mu nshiku $days: $doses. |  |  |
| Mother holding her baby | Mayi atanyamula mwana wake | Nyina akumbatile umwana wakwe |  |  |
| Child health | Thanzi la mwana | Ubumi bwa mwana |  |  |
| Reminders before and after your baby’s vaccine visits. | Zikumbutso musanapite ndi mutapita ku katemera wa mwana wanu. | Ifyebukisho ilyo tamulaya na pa numa ya kuya ku nshindano sha mwana wenu. |  |  |
| Your baby’s records could not be loaded | Zolemba za mwana wanu sizinatsegulidwe | Ifyalembwa fya mwana wenu tafyaisile |  |  |
| Check your connection and try again. | Onani intaneti yanu ndipo yesaninso. | Moneni intaneti yenu no kweshako na kabili. |  |  |
| Baby has arrived? | Mwana wabadwa? | Umwana nafyalwa? |  |  |
| Add birth details to start your baby’s vaccination card | Onjezani zambiri za kubadwa kuti muyambe khadi la katemera la mwana wanu | Lundeni ifya kufyalwa pa kutendeka akalata ka nshindano ka mwana wenu |  |  |
| Cycle | Msambo | Ubulwele bwa mweshi |  |  |
| Pregnancy | Mimba | Ifumo |  |  |
| Pregnancy tips are paused. Your baby’s vaccines and growth are on Track. | Malangizo a mimba ayimitsidwa. Katemera ndi kukula kwa mwana wanu zili pa Track. | Amafunde ya fumo yaiminishiwa. Inshindano no kukula kwa mwana wenu fili pa Track. |  |  |
| Review health profile | Onaninso mbiri ya thanzi lanu | Moneni na kabili ifya bumi bwenu |  |  |
| Following your baby’s health | Kutsatira thanzi la mwana wanu | Ukukonka ubumi bwa mwana wenu |  |  |
| I’ve had my baby | Ndabereka mwana wanga | Nafyala umwana wandi |  |  |
| Vitamin A and deworming | Vitamini A ndi mankhwala a njoka za m'mimba | Vitamini A no muti wa nsoka sha mu nda |  |  |
| Every 6 months until age 5 | Miyezi 6 iliyonse mpaka zaka 5 | Cila myeshi 6 ukufika ku myaka 5 |  |  |
| Next round | Gawo lotsatira | Umuku ukonkapo |  |  |
| Not recorded | Sizinalembedwe | Tafyalembwa |  |  |
| Clinic visit booked | Ulendo wa ku chipatala wakonzedwa | Inshita ya kuya ku kiliniki naipekanishiwa |  |  |
| Visit not recorded | Ulendo sunalembedwe | Ukuya takwalembwa |  |  |
| Your visit on | Ulendo wanu wa pa | Ukuya kwenu pa |  |  |
| was missed. You can book again. | sunachitike. Mukhoza kupanganso nthawi. | takwacitike. Kuti mwaipusha na kabili inshita. |  |  |
| Book again | Pangani nthawi kachiwiri | Ipusheni na kabili |  |  |
| Book a clinic visit | Pangani nthawi yokacheza ku chipatala | Ipusheni inshita ya kuya ku kiliniki |  |  |
| Child health visit for | Ulendo wa thanzi la mwana wa | Ukuya kwa bumi bwa mwana pali |  |  |
| Clinic visit coming up | Ulendo wa ku chipatala ukubwera | Ukuya ku kiliniki kulepalama |  |  |
| Clinic visit to catch up | Ulendo wa ku chipatala wokwaniritsa katemera wotsalira | Ukuya ku kiliniki ukulubula inshindano ishashala |  |  |
| Birth dose window passed. Ask your clinic. | Nthawi ya katemera wa pobadwa yadutsa. Funsani chipatala chanu. | Inshita ya nshindano sha pa kufyalwa yapita. Ipusheni kiliniki yenu. |  |  |
| Usual age has passed. Ask your clinic. | Msinkhu woyenera wadutsa. Funsani chipatala chanu. | Imyaka iyalinga yapita. Ipusheni kiliniki yenu. |  |  |
| Ask your clinic | Funsani chipatala chanu | Ipusheni kiliniki yenu |  |  |
| Due | Nthawi yake | Inshita yaisa |  |  |
| Vaccines due now | Katemera wa tsopano | Inshindano sha nomba |  |  |
| Child Health ID | Nambala ya Thanzi la Mwana | Inambala ya Bumi bwa Mwana |  |  |
| Show this at the clinic so your health worker opens the right card. | Onetsani izi ku chipatala kuti wogwira ntchito ya zaumoyo atsegule khadi loyenera. | Langeni ici ku kiliniki pa kuti umubomfi wa bumi aisule akalata akalinga. |  |  |
| Show this to your health worker | Onetsani izi kwa wogwira ntchito ya zaumoyo | Langeni ici ku mubomfi wa bumi |  |  |
| Share health card | Gawanani khadi la thanzi | Abuleni akalata ka bumi |  |  |
| A PDF of vaccines and growth to print or send | PDF ya katemera ndi kukula yosindikiza kapena kutumiza | PDF ya nshindano no kukula iya kupulinta nangu ukutuma |  |  |
| The card could not be prepared. Please try again. | Khadi silinakonzedwe. Chonde yesaninso. | Akalata takapekanishiwe. Napapata eshenipo na kabili. |  |  |

| Head | Mutu | Umutwe |  |  |
| Head size chart compared with the WHO growth reference. | Tchati cha kukula kwa mutu poyerekeza ndi muyezo wa kukula wa WHO. | Icipande ca bukulu bwa mutwe icalinganishiwa ku cipimo ca kukula ca WHO. |  |  |

| Danger signs: when to go to the clinic | Zizindikiro zoopsa: nthawi yopita ku chipatala | Ifishibilo fya busanso: ilyo mufwile ukuya ku kiliniki |  |  |
| The signs that mean your baby needs a health worker today. | Zizindikiro zosonyeza kuti mwana wanu akufunika wogwira ntchito ya zaumoyo lero. | Ifishibilo ifilanga ukuti umwana wenu alekabila umubomfi wa bumi lelo. |  |  |
| Most days a baby who feeds, sleeps and wakes is doing well. Some signs mean a baby is very ill and must be seen the same day. Learn them now so you can act quickly. | Masiku ambiri mwana amene amayamwa, kugona ndi kudzuka ali bwino. Zizindikiro zina zimasonyeza kuti mwana akudwala kwambiri ndipo ayenera kuonedwa tsiku lomwelo. Aphunzireni tsopano kuti muchitepo kanthu mwachangu. | Inshiku ishingi umwana uulya, uulala kabili uubuka ali bwino. Ifishibilo fimo filanga ukuti umwana alelwala sana kabili afwile ukumonwa ubushiku bwine bulya. Sambilileni fyene nomba pa kuti mucitepo bwangu. |  |  |
| In a newborn (first 2 months) | Mwa mwana wakhanda (miyezi iwiri yoyamba) | Ku mwana uwafyalwa nomba (imyeshi 2 iya kubalilapo) |  |  |
| Not feeding well, or too weak to suck. | Sakuyamwa bwino, kapena ndi wofooka kwambiri kuyamwa. | Talelya bwino, nangu ali umunaka sana ukuonka. |  |  |
| Fits (convulsions). | Kukomoka (kugwidwa). | Ukupoma (ifyaswa). |  |  |
| Fast breathing, or the chest pulls in with each breath. | Kupuma mofulumira, kapena chifuwa chimalowa mkati akapuma. | Ukupema bwangu, nangu icifuba cilengila mu kati lyonse ilyo alepema. |  |  |
| Feels hot with fever, or feels cold to touch. | Akutentha thupi, kapena thupi lake lazizira. | Alekaba umubili, nangu umubili wakwe walitalala. |  |  |
| Moves only when touched, or does not move at all. | Amasuntha pokhapokha mukamukhudza, kapena sakusuntha konse. | Alesela fye nga mwamukumya, nangu tala sela nakalya. |  |  |
| Yellow palms or soles. | Zikhatho kapena mapazi achikasu. | Ifiganza nangu amakasa ayakashikila. |  |  |
| Redness, pus or a bad smell around the cord. | Kufiira, mafinya kapena fungo loipa pa mchombo. | Ukukashika, amafinya nangu icinunko icibi pa mufolo. |  |  |
| In an older baby or young child | Mwa mwana wamkulu kapena mwana wamng'ono | Ku mwana uwakulako nangu umwana umunono |  |  |
| Cannot drink or breastfeed. | Sangathe kumwa kapena kuyamwa. | Tafilwa ukunwa nangu ukuonka. |  |  |
| Vomits everything they eat or drink. | Amasanza chilichonse chimene wadya kapena kumwa. | Alaluka conse ico alya nangu ukunwa. |  |  |
| Has had fits (convulsions). | Wakhala akukomoka (kugwidwa). | Alipomene (ifyaswa). |  |  |
| Is very sleepy and hard to wake. | Ali ndi tulo kwambiri ndipo ndi wovuta kudzutsa. | Alelala sana kabili cayafya ukumubusha. |  |  |
| Breathes fast or with difficulty. | Amapuma mofulumira kapena movutikira. | Alepema bwangu nangu mu kucula. |  |  |
| Has blood in the stool. | Ali ndi magazi m'chimbudzi. | Ali no mulopa mu mafi. |  |  |
| While you go | Pamene mukupita | Ilyo muleya |  |  |
| Keep breastfeeding or giving fluids if your baby can drink. | Pitirizani kuyamwitsa kapena kupereka zakumwa ngati mwana wanu angathe kumwa. | Twalilileni ukonsha nangu ukupeela ifyakunwa nga umwana wenu kuti anwa. |  |  |
| Keep your baby warm, skin to skin if small. | Mutenthetseni mwana wanu, khungu ndi khungu ngati ndi wamng'ono. | Kafyeni umwana wenu, umubili ku mubili nga mwaice. |  |  |
| Take the baby’s health card and any medicines you were given. | Tengani khadi la thanzi la mwana ndi mankhwala aliwonse amene munapatsidwa. | Sendeni akalata ka bumi ka mwana ne miti iyo mwapeelwe. |  |  |
| Any one of these signs is enough. Do not wait to see if it passes. | Chizindikiro chimodzi chokha ndi chokwanira. Musadikire kuti muone ngati chidzatha. | Icishibilo cimo fye calikumana. Mwilolela ukumona nga cilapwa. |  |  |
| Breastfeeding in the first 6 months | Kuyamwitsa m'miyezi 6 yoyamba | Ukonsha mu myeshi 6 iya kubalilapo |  |  |
| Breast milk alone gives your baby all the food and water they need. | Mkaka wa m'mawere wokha umapatsa mwana wanu chakudya ndi madzi onse amene akufunika. | Umukaka wa mabele weka upeela umwana wenu ifyakulya na menshi yonse ayo alekabila. |  |  |
| For the first 6 months, breast milk is the only food and drink your baby needs, even in hot weather. It protects against diarrhoea and chest infections. | M'miyezi 6 yoyamba, mkaka wa m'mawere ndi chakudya ndi chakumwa chokhacho chimene mwana wanu akufunika, ngakhale nyengo ikutentha. Umateteza ku kutsegula m'mimba ndi matenda a pachifuwa. | Mu myeshi 6 iya kubalilapo, umukaka wa mabele e cakulya ne cakunwa ceka ico umwana wenu alekabila, nangu ni lintu kwakaba. Ucingilila ku kupolomya na malwele ya pa cifuba. |  |  |
| Getting started | Kuyamba | Ukutendeka |  |  |
| Put your baby to the breast within the first hour after birth. | Yamwitsani mwana wanu mkati mwa ola loyamba atabadwa. | Onsheni umwana wenu mu nsa ya kubalilapo pa numa ya kufyalwa. |  |  |
| The first yellow milk (colostrum) is precious. Give it all to your baby. | Mkaka woyamba wachikasu (colostrum) ndi wamtengo wapatali. Mupatseni mwana wanu wonse. | Umukaka wa kubalilapo uwakashikila (colostrum) wa mutengo. Peeleni wonse ku mwana wenu. |  |  |
| Give no water, tea, gripe water or other foods before 6 months. | Musapereke madzi, tiyi, gripe water kapena zakudya zina asanakwanitse miyezi 6. | Mwipeela amenshi, tii, gripe water nangu ifyakulya fimbi ilyo ashilafika imyeshi 6. |  |  |
| Feeding well | Kudyetsa bwino | Ukulisha bwino |  |  |
| Feed whenever your baby wants, day and night, at least 8 times in 24 hours. | Yamwitsani nthawi iliyonse mwana akufuna, usana ndi usiku, osachepera ka 8 m'maola 24. | Onsheni lyonse ilyo umwana afwaya, akasuba no busiku, te ukucepa ku miku 8 mu nsa 24. |  |  |
| Let your baby finish one breast before offering the other. | Lolani mwana wanu amalize bere limodzi musanamupatse lina. | Lekeni umwana wenu apwishe ibele limo ilyo tamulamupeela limbi. |  |  |
| Good attachment: the mouth is wide open, the lower lip turned out, and more of the dark skin is seen above the mouth than below. | Kuyamwa bwino: pakamwa patsegulidwa kwambiri, mlomo wa pansi watembenukira kunja, ndipo khungu lakuda limaoneka kwambiri pamwamba pa pakamwa kuposa pansi. | Ukwikata bwino: akanwa kaisuka sana, umulomo wa pe samba wapilibukila ku nse, kabili ikoba ilyafiita limoneka sana pa muulu wa kanwa ukucila pe samba. |  |  |
| A baby who has enough milk passes urine 6 or more times a day. | Mwana amene akupeza mkaka wokwanira amakodza ka 6 kapena kuposerapo pa tsiku. | Umwana uulepoka umukaka uwakumana asunda imiku 6 nangu ukucilapo pa bushiku. |  |  |
| Caring for yourself | Kudzisamalira | Ukuisakamana |  |  |
| Eat an extra meal each day and drink when you feel thirsty. | Idyani chakudya chowonjezera tsiku lililonse ndipo imwani mukamva ludzu. | Lyeni icakulya icilundwa cila bushiku kabili nweni ilyo mwaumfwa icikabilila. |  |  |
| Rest when the baby sleeps, and ask family to help with other work. | Pumulani mwana akagona, ndipo pemphani abale akuthandizeni ntchito zina. | Tuusheni ilyo umwana alala, kabili ipusheni ulupwa ukumwafwa ku milimo imbi. |  |  |
| Painful or cracked nipples usually mean the attachment needs help. A health worker can show you. | Nsonga za mawere zopweteka kapena zong'ambika nthawi zambiri zimasonyeza kuti kuyamwa kukufunika thandizo. Wogwira ntchito ya zaumoyo angakusonyezeni. | Insonga sha mabele ishikalipa nangu ishalepuka limo limo filanga ukuti ukwikata kulekabila ubwafwilisho. Umubomfi wa bumi kuti amulanga. |  |  |
| Your baby is not feeding well or is too weak to suck. | Mwana wanu sakuyamwa bwino kapena ndi wofooka kwambiri kuyamwa. | Umwana wenu talelya bwino nangu ali umunaka sana ukuonka. |  |  |
| Your baby passes very little urine or seems dry. | Mwana wanu akukodza pang'ono kwambiri kapena akuoneka wouma. | Umwana wenu asunda panono sana nangu amoneka uwauma. |  |  |
| You have a hot, painful, red area on your breast with fever. | Muli ndi malo otentha, opweteka, ofiira pa bere ndi kutentha thupi. | Muli no mwanya uwakaba, uukalipa, uwakashika pe bele kabili mulekaba umubili. |  |  |
| First foods from 6 months | Zakudya zoyamba kuyambira miyezi 6 | Ifyakulya fya kubalilapo ukufuma ku myeshi 6 |  |  |
| Keep breastfeeding and add soft, thick, varied foods. | Pitirizani kuyamwitsa ndipo onjezerani zakudya zofewa, zokhuthala, zosiyanasiyana. | Twalilileni ukonsha kabili lundeni ifyakulya ifyanaka, ifyafina, ifyapusanapusana. |  |  |
| From 6 months your baby needs more than breast milk. Keep breastfeeding until 2 years or longer, and add other foods little by little. | Kuyambira miyezi 6 mwana wanu amafunika zambiri kuposa mkaka wa m'mawere. Pitirizani kuyamwitsa mpaka zaka 2 kapena kuposerapo, ndipo onjezerani zakudya zina pang'onopang'ono. | Ukufuma ku myeshi 6 umwana wenu alekabila ifingi ukucila umukaka wa mabele. Twalilileni ukonsha ukufika ku myaka 2 nangu ukucilapo, kabili lundeni ifyakulya fimbi panono panono. |  |  |
| What to give | Zoyenera kupereka | Ifya kupeela |  |  |
| Start with thick porridge, thick enough to stay on the spoon. | Yambani ndi phala lokhuthala, lokhuthala moti limakhala pa supuni. | Tendekeni ne sumbu ilyafina, ilyafina ica kuti lyaikala pa supuni. |  |  |
| Add foods with energy and goodness: pounded groundnuts, mashed beans, eggs, kapenta or other fish, and meat when you can. | Onjezerani zakudya zopatsa mphamvu ndi thanzi: mtedza wosinja, nyemba zophwanyidwa, mazira, kapenta kapena nsomba zina, ndi nyama mukatha. | Lundeni ifyakulya ifipeela amaka no bumi: ntongwe iyatwa, ifyabo ifyashuka, amani, kapenta nangu isabi limbi, ne nama ilyo mwakwata. |  |  |
| Add mashed vegetables and fruit: pumpkin, pumpkin leaves, sweet potato, mango, banana. | Onjezerani masamba ndi zipatso zophwanyidwa: dzungu, masamba a dzungu, mbatata, mango, nthochi. | Lundeni umusalu ne fisabo ifyashuka: icipwa, umusalu wa cipwa, ifyumbu, imyungu, inkonde. |  |  |
| Each day, try to give foods from several of these groups. | Tsiku lililonse, yesani kupereka zakudya za m'magulu angapo awa. | Cila bushiku, eseni ukupeela ifyakulya ukufuma mu mibele iingi iyi. |  |  |
| How often | Kangati | Imiku inga |  |  |
| 6 to 8 months: 2 to 3 small meals a day, plus breastfeeding. | Miyezi 6 mpaka 8: zakudya zazing'ono 2 mpaka 3 pa tsiku, kuphatikiza kuyamwa. | Imyeshi 6 ukufika 8: ifyakulya ifinono 2 ukufika 3 pa bushiku, pamo no konka. |  |  |
| 9 to 23 months: 3 to 4 meals a day, plus 1 or 2 snacks such as fruit. | Miyezi 9 mpaka 23: zakudya 3 mpaka 4 pa tsiku, kuphatikiza zokhwasula-khwasula 1 kapena 2 monga zipatso. | Imyeshi 9 ukufika 23: ifyakulya 3 ukufika 4 pa bushiku, pamo ne fyakulya ifinono 1 nangu 2 pamo nga ifisabo. |  |  |
| Give a little more food as your child grows. | Perekani chakudya chowonjezereka pang'ono pamene mwana akukula. | Peeleni icakulya icingi panono ilyo umwana alekula. |  |  |
| Feeding with care | Kudyetsa mosamala | Ukulisha mu kusakamana |  |  |
| Wash your hands and your child’s hands before eating. | Sambani m'manja mwanu ndi m'manja mwa mwana musanadye. | Sambeni iminwe yenu ne minwe ya mwana ilyo tamulalya. |  |  |
| Use a clean cup and bowl. Avoid feeding bottles, which are hard to keep clean. | Gwiritsani ntchito kapu ndi mbale zoyera. Pewani mabotolo odyetsera, omwe ndi ovuta kuwasunga oyera. | Bomfyeni inkombo no mbale ifyasanguluka. Taluleni ku mabotolo ya kulishishamo, ayo cayafya ukusunga ayasanguluka. |  |  |
| Feed slowly and patiently, and encourage your child to eat. Do not force. | Dyetsani pang'onopang'ono ndi moleza mtima, ndipo limbikitsani mwana kudya. Musamukakamize. | Lisheni panono panono mu kushipikisha, kabili koseleleni umwana ukulya. Mwimupatikisha. |  |  |
| Keep feeding during and after illness, and give extra food afterwards. | Pitirizani kudyetsa panthawi ya matenda ndi pambuyo pake, ndipo perekani chakudya chowonjezera pambuyo pake. | Twalilileni ukulisha ilyo alelwala na pa numa, kabili peeleni icakulya icilundwa pa numa. |  |  |
| Your child refuses food for more than a day, or cannot drink. | Mwana wanu akukana chakudya kwa tsiku loposa limodzi, kapena sangathe kumwa. | Umwana wenu akaana icakulya ukucila ubushiku bumo, nangu tafilwa ukunwa. |  |  |
| Your health worker says your child is below the expected growth range. | Wogwira ntchito ya zaumoyo akuti mwana wanu ali pansi pa malire oyembekezeka a kukula. | Umubomfi wa bumi atila umwana wenu ali pe samba lya mipaka ya kukula iyo twalolela. |  |  |
| Diarrhoea: ORS and zinc | Kutsegula m'mimba: ORS ndi zinc | Ukupolomya: ORS na zinc |  |  |
| Replace lost water with ORS, keep feeding, and give zinc as advised. | Bwezerani madzi otayika ndi ORS, pitirizani kudyetsa, ndipo perekani zinc monga mwalangizidwa. | Bweseni amenshi ayaya na ORS, twalilileni ukulisha, kabili peeleni zinc nga fintu mwasokwa. |  |  |
| Diarrhoea is three or more watery stools in a day. The danger is losing too much water. ORS and zinc, given early, help a child recover safely. | Kutsegula m'mimba ndi chimbudzi chamadzi katatu kapena kuposerapo pa tsiku. Choopsa ndi kutaya madzi ochuluka. ORS ndi zinc, zoperekedwa msanga, zimathandiza mwana kuchira bwinobwino. | Ukupolomya mafi aya menshi imiku itatu nangu ukucilapo pa bushiku. Ubusanso kulufya amenshi ayengi. ORS na zinc, nga fyapeelwa bwangu, filaafwa umwana ukupola bwino. |  |  |
| Start at home straight away | Yambani kunyumba nthawi yomweyo | Tendekeni ku ng'anda apo pene |  |  |
| Give ORS (oral rehydration salts) mixed exactly as the packet says, with clean water. | Perekani ORS (mchere wobwezeretsa madzi) wosakaniza monga momwe paketi ikunenera, ndi madzi oyera. | Peeleni ORS (umucele wa kubwesesha amenshi) uwasakanishiwa nga fintu paketi ilanda, na menshi ayasanguluka. |  |  |
| Give small sips from a cup after each loose stool. If your child vomits, wait 10 minutes, then give more slowly. | Perekani kumwa pang'ono ndi kapu pambuyo pa chimbudzi chilichonse chamadzi. Ngati mwana asanza, dikirani mphindi 10, kenako perekani pang'onopang'ono. | Peeleni ukunwa panono ne nkombo pa numa ya kupolomya konse. Nga umwana aluka, lolelapo iminiti 10, lyena peeleni panono panono. |  |  |
| Keep breastfeeding, and keep giving food to older children. | Pitirizani kuyamwitsa, ndipo pitirizani kupereka chakudya kwa ana akuluakulu. | Twalilileni ukonsha, kabili twalilileni ukupeela icakulya ku bana abakulako. |  |  |
| Get zinc from the clinic or pharmacy and give it every day for as many days as the health worker says, even after the diarrhoea stops. | Tengani zinc ku chipatala kapena ku famasi ndipo muipereke tsiku lililonse kwa masiku amene wogwira ntchito ya zaumoyo wanena, ngakhale kutsegula m'mimba kutatha. | Sendeni zinc ku kiliniki nangu ku famasi kabili ipeeleni cila bushiku inshiku ishilya umubomfi wa bumi alanda, nangu ukupolomya kwapwa. |  |  |
| Prevent the next time | Pewani nthawi ina | Cingilileni umuku ukonkapo |  |  |
| Wash hands with soap after the toilet, after changing nappies and before preparing food. | Sambani m'manja ndi sopo mutachoka kuchimbudzi, mutasintha matewera komanso musanakonze chakudya. | Sambeni iminwe ne sopo pa numa ya kufuma ku cimbusu, pa numa ya kwalula ifitambala fya mwana na ilyo tamulapekanya icakulya. |  |  |
| Use safe water: boiled, or treated with chlorine. | Gwiritsani ntchito madzi abwino: owiritsa, kapena othiridwa chlorine. | Bomfyeni amenshi ayasuma: ayabilishiwa, nangu ayabikwamo chlorine. |  |  |
| Use a latrine and keep it clean. | Gwiritsani ntchito chimbudzi ndipo chisungeni choyera. | Bomfyeni icimbusu kabili icisungeni icasanguluka. |  |  |
| Blood in the stool. | Magazi m'chimbudzi. | Umulopa mu mafi. |  |  |
| Your child cannot drink, drinks poorly, or vomits everything. | Mwana wanu sangathe kumwa, akumwa movutikira, kapena akusanza chilichonse. | Umwana wenu tafilwa ukunwa, alenwa mu kucula, nangu aluka conse. |  |  |
| Your child is very sleepy or hard to wake. | Mwana wanu ali ndi tulo kwambiri kapena ndi wovuta kudzutsa. | Umwana wenu alelala sana nangu cayafya ukumubusha. |  |  |
| Sunken eyes, or the skin goes back slowly when pinched. | Maso olowa mkati, kapena khungu limabwerera pang'onopang'ono mukalitsina. | Amenso ayaingila mu kati, nangu ikoba libwela panono panono nga mwalikonta. |  |  |
| The diarrhoea lasts more than 14 days. | Kutsegula m'mimba kwapitirira masiku 14. | Ukupolomya kwacila inshiku 14. |  |  |
| Sleeping under a treated net | Kugona pansi pa neti ya mankhwala | Ukulala mu kati ka bunyantanda ubwa muti |  |  |
| A treated net every night is the best protection from malaria. | Neti ya mankhwala usiku uliwonse ndi chitetezo chabwino kwambiri ku malungo. | Ubunyantanda ubwa muti cila bushiku e cicingilila icisuma sana ku malaria. |  |  |
| Malaria is spread by mosquitoes that bite at night. Young children and pregnant women are at highest risk. A net treated with insecticide protects while you sleep. | Malungo amafalitsidwa ndi udzudzu umene umaluma usiku. Ana aang'ono ndi amayi apakati ali pa chiopsezo chachikulu. Neti yothiridwa mankhwala imateteza mukamagona. | Malaria isambanishiwa ne nsenshi ishiluma ubushiku. Abana abanono na banamayo abali ne fumo e bali mu busanso ukucila. Ubunyantanda ubwabikwamo umuti bucingilila ilyo mulelala. |  |  |
| Using the net | Kugwiritsa ntchito neti | Ukubomfya ubunyantanda |  |  |
| Your baby sleeps under the net every night, all year, not only in the rainy season. | Mwana wanu amagona pansi pa neti usiku uliwonse, chaka chonse, osati nyengo ya mvula yokha. | Umwana wenu alala mu kati ka bunyantanda cila bushiku, umwaka onse, te mu nshita ya mfula fye. |  |  |
| Tuck the edges under the mattress or mat so mosquitoes cannot get in. | Lowetsani m'mbali mwake pansi pa matiresi kapena mphasa kuti udzudzu usalowe. | Ingisheni imbali shabo pe samba lya matilesi nangu ubusasa pa kuti insenshi shiingila. |  |  |
| Hang the net before dark, and keep it down until morning. | Mangani neti kusanade, ndipo isiyeni pansi mpaka m'mawa. | Kakeni ubunyantanda ilyo kushilafita, kabili mubuleke pe samba ukufika ulucelo. |  |  |
| Caring for the net | Kusamalira neti | Ukusakamana ubunyantanda |  |  |
| Repair holes quickly with a needle and thread. | Konzani mabowo mwachangu ndi singano ndi ulusi. | Lungikeni amabwe bwangu ne nshindano no lushishi. |  |  |
| Wash it gently with mild soap, no more than a few times a year, and dry it in the shade. | Muichape mofatsa ndi sopo wofewa, osaposa kangapo pa chaka, ndipo muiumitse pamthunzi. | Bucapeni mu kusakamana ne sopo uwanaka, te ukucila imiku inono mu mwaka, kabili mubuumishe mu cintelelwe. |  |  |
| Ask your clinic about getting a new net when yours is old or torn. | Funsani chipatala chanu za kupeza neti yatsopano ngati yanu yakalamba kapena yang'ambika. | Ipusheni kiliniki yenu pa kupoka ubunyantanda ubupya nga ubwenu nabukota nangu nabulepuka. |  |  |
| Your child has a fever. Every fever in a young child should be tested for malaria the same day. | Mwana wanu akutentha thupi. Kutentha thupi kulikonse kwa mwana wamng'ono kuyenera kuyezedwa malungo tsiku lomwelo. | Umwana wenu alekaba umubili. Ukukaba umubili konse ku mwana umunono kufwile ukupimwa malaria ubushiku bwine bulya. |  |  |
| Why vaccines matter | Chifukwa chake katemera ndi wofunika | Umulandu inshindano shacindama |  |  |
| Each visit protects your child from a serious illness. | Ulendo uliwonse umateteza mwana wanu ku matenda aakulu. | Ukuya konse kucingilila umwana wenu ku bulwele ubukalamba. |  |  |
| Vaccines teach your child’s body to fight illnesses such as measles, polio, pneumonia, severe diarrhoea and malaria before they meet them. They are free at government clinics. | Katemera amaphunzitsa thupi la mwana wanu kulimbana ndi matenda monga chikuku, polio, chibayo, kutsegula m'mimba kwambiri ndi malungo asanakumane nawo. Ndi aulere m'zipatala za boma. | Inshindano shisambilisha umubili wa mwana wenu ukulwa na malwele pamo nga ubukambi, polio, icifuba ca nimonia, ukupolomya sana na malaria ilyo ashilakumanya nayo. Shaba fye ku makiliniki ya buteko. |  |  |
| Making each visit count | Kupindula ndi ulendo uliwonse | Ukulenga ukuya konse ukubomba |  |  |
| Take the baby’s health card to every visit, and keep it safe at home. | Tengani khadi la thanzi la mwana ku ulendo uliwonse, ndipo lisungeni bwino kunyumba. | Sendeni akalata ka bumi ka mwana lyonse ilyo muleya, kabili mukasunge bwino ku ng'anda. |  |  |
| Your baby needs several visits in the first 18 months. The Baby tab shows the next one. | Mwana wanu amafunika maulendo angapo m'miyezi 18 yoyamba. Tabu ya Mwana imaonetsa wotsatira. | Umwana wenu alekabila ukuya imiku iingi mu myeshi 18 iya kubalilapo. Itabu lya Mwana lilanga ukonkapo. |  |  |
| If a visit is missed, go as soon as you can. It is not too late, and the clinic will help your child catch up. | Ngati ulendo waphonyedwa, pitani mwachangu momwe mungathere. Sinachedwe, ndipo chipatala chidzathandiza mwana wanu kukwaniritsa. | Nga mwafilwa ukuya, kabiyeni bwangu nga fintu kuti mwacita. Tacilachelwa, kabili kiliniki ikaafwa umwana wenu ukulubula. |  |  |
| After a vaccine | Mutalandira katemera | Pa numa ya nshindano |  |  |
| A little soreness, crying or a mild fever for a day is common and passes. | Kupweteka pang'ono, kulira kapena kutentha thupi pang'ono kwa tsiku limodzi ndi zachilendo ndipo zimatha. | Ukukalipa panono, ukulila nangu ukukaba umubili panono ubushiku bumo calicishibwa kabili cilapwa. |  |  |
| Keep breastfeeding and comfort your baby. | Pitirizani kuyamwitsa ndipo mutonthozeni mwana wanu. | Twalilileni ukonsha kabili sansamukeni umwana wenu. |  |  |
| Ask the nurse what was given and when to come back. | Funsani namwino zimene zaperekedwa komanso nthawi yobwereranso. | Ipusheni nesi ico bapeele na lintu mukabwelela. |  |  |
| High fever, fits, or your baby is very sleepy or will not feed after a vaccine. | Kutentha thupi kwambiri, kukomoka, kapena mwana wanu ali ndi tulo kwambiri kapena sakufuna kuyamwa pambuyo pa katemera. | Ukukaba umubili sana, ukupoma, nangu umwana wenu alelala sana nangu takana ukonka pa numa ya nshindano. |  |  |
| Swelling at the injection site that keeps growing after 2 days. | Kutupa pamalo obayira komwe kukupitirira kukula patadutsa masiku 2. | Ukufimba pa mwanya wa nshindano ukutwalilila ukukula pa numa ya nshiku 2. |  |  |
| Caring for your baby | Kusamalira mwana wanu | Ukusakamana umwana wenu |  |  |
| Short guides you can read any time | Malangizo achidule amene mungawerenge nthawi iliyonse | Amafunde ayepi ayo kuti mwabelenga inshita iili yonse |  |  |
| Go to the clinic today | Pitani ku chipatala lero | Kabiyeni ku kiliniki lelo |  |  |
| Go to the clinic today if | Pitani ku chipatala lero ngati | Kabiyeni ku kiliniki lelo nga |  |  |
| More baby-care guides | Malangizo ena osamalira mwana | Amafunde yambi aya kusakamana umwana |  |  |
| All danger signs | Zizindikiro zonse zoopsa | Ifishibilo fyonse fya busanso |  |  |
| Find care | Pezani chithandizo | Fwaileni ubwafwilisho |  |  |
| min read | mphindi zowerenga | iminiti ya kubelenga |  |  |
| Written from WHO and UNICEF family health practices. Every baby is different: ask your health worker about yours. | Zalembedwa kuchokera ku njira za thanzi la banja za WHO ndi UNICEF. Mwana aliyense ndi wosiyana: funsani wogwira ntchito ya zaumoyo za mwana wanu. | Fyalembwa ukufuma ku mibele ya bumi bwa ndupwa iya WHO na UNICEF. Umwana onse alipusana: ipusheni umubomfi wa bumi pa mwana wenu. |  |  |
