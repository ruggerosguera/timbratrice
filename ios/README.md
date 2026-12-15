# Timbratrice RS per iPhone

Il target **TimbratriceRS** apre il portale Timbratrice RS in una finestra WebKit con accesso per dipendenti e titolari. Il bundle è `it.rsautomation.timbratrice.ios`. La prima beta parte da `1.0 (1)` e supporta iPhone da iOS 16.

I dati WebKit rimangono nel contenitore dell’app. Chi usa già il portale da Safari deve accedere nell’app. Eventuali timbrature rimaste in attesa in Safari si sincronizzano riaprendo quel portale online. Per usare la timbratura offline nella beta, aprire il portale dipendente online nella stessa giornata e lasciarlo disponibile fino alla sincronizzazione. La posizione approssimativa è facoltativa e usa il permesso iOS durante l’uso. Il portale resta accessibile durante i controlli pubblicitari. Il banner nativo demo da 320 × 50 pt compare solo quando Google UMP consente la richiesta e il banner è pronto. Il percorso di acquisto Google Play è specifico per Android.

## Verifiche e firma

`bash ios/ci/check-ios.sh` genera il progetto e lancia i test su un simulatore iPhone macOS. Prima del test su iPhone servono un’azienda di prova e account di prova separati per titolare e dipendente. Verificare ingresso, pausa e uscita, sincronizzazione al ritorno della rete, riapertura con la sessione, posizione consentita e negata, revoca dei permessi, link esterni, CSV e stampa. Gli avvisi del portale funzionano mentre è aperto. Le notifiche di sistema richiedono un’integrazione iOS dedicata.

Il workflow `timbratrice-ios-testflight` usa un profilo, una scheda e un’integrazione App Store Connect dedicati a Timbratrice RS nel team Apple verificato. Il caricamento è manuale e invia il pacchetto ad App Store Connect per l’elaborazione, senza promuoverlo alla distribuzione esterna. Il primo test esterno e il link pubblico TestFlight dipendono dalla configurazione del gruppo, dai dati di revisione effettivi e dall’esito di Apple. Un aggiornamento dopo il primo caricamento deve usare un numero di build più alto.
