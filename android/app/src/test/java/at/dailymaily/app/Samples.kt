package at.dailymaily.app

/** Beispiel-JSON genau im Format von worker/worker.js (todayPayload, publicUser …). */
object Samples {
    const val TODAY_BEFORE = """{"date":"2026-12-12","question":{"text":"Welche Farbe hat deine Hose heute?","emoji":"👖","type":"choice","options":["Schwarz","Weiß","Grau","Blau"]},"myAnswer":null,"sameCity":null,"sameAsMe":null,"total":3,"stats":null,"allCities":null,"topCities":[{"city":"Wien","count":2},{"city":"Graz","count":1}],"feed":null,"nextQuestionIn":45296000}"""

    const val USER = """{"username":"Peter87","city":"Wien","points":12,"level":1,"nextLevelAt":50,"streak":2,"bestStreak":2,"totalAnswers":2,"answeredToday":true,"badges":[{"id":"first","name":"Erste Antwort","emoji":"🌱","earned":true},{"id":"streak3","name":"3-Tage-Streak","emoji":"🔥","earned":false}],"createdAt":"2026-12-10T10:00:00.000Z"}"""

    const val ANSWER_GUEST = """{"date":"2026-12-12","question":{"text":"Welche Farbe hat deine Hose heute?","emoji":"👖","type":"choice","options":["Schwarz","Weiß","Grau","Blau"]},"myAnswer":"Grau","sameCity":{"city":"Wien","others":1,"total":2,"cityTotal":3},"sameAsMe":{"others":2,"total":3,"pct":75,"rank":1},"total":4,"stats":[{"answer":"Grau","count":3,"pct":75},{"answer":"Blau","count":1,"pct":25}],"allCities":["Graz","Wien"],"topCities":[{"city":"Wien","count":3},{"city":"Graz","count":1}],"feed":[{"name":"Anna","city":"Wien","answer":"Grau","guest":true,"time":1765530000000}],"nextQuestionIn":45000000,"guestId":"0123456789abcdef0123456789abcdef"}"""

    const val ANSWER_USER = """{"date":"2026-12-12","question":{"text":"Wie ist deine Laune heute?","emoji":"😄","type":"text","options":null},"myAnswer":"Super","sameCity":{"city":"Wien","others":0,"total":1,"cityTotal":1},"sameAsMe":{"others":0,"total":1,"pct":100,"rank":1},"total":1,"stats":[{"answer":"Super","count":1,"pct":100}],"allCities":["Wien"],"topCities":[{"city":"Wien","count":1}],"feed":[],"nextQuestionIn":1000,"reward":{"points":12,"streak":2,"newBadges":[{"name":"Erste Antwort","emoji":"🌱"}]},"user":$USER}"""

    const val CITY = """{"city":"Graz","isOwnCity":false,"myAnswer":"Grau","total":5,"same":2,"top":[{"answer":"Blau","count":3},{"answer":"Grau","count":2}]}"""

    const val LEADERBOARD = """{"byStreak":[{"username":"Peter87","city":"Wien","streak":2,"bestStreak":2,"points":12,"level":1}],"byPoints":[{"username":"Peter87","city":"Wien","streak":2,"bestStreak":2,"points":12,"level":1}]}"""
}
