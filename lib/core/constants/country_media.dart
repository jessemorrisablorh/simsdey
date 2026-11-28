class CountryMediaData {
  final String code;
  final String assetPath;
  final String imageUrl;
  final String primaryNetwork;
  final List<String> supportedNetworks;
  final String speed;
  final String capitalOrCity;
  final String landmarkName;

  const CountryMediaData({
    required this.code,
    required this.assetPath,
    required this.imageUrl,
    required this.primaryNetwork,
    required this.supportedNetworks,
    this.speed = '4G LTE / 5G Ultra',
    this.capitalOrCity = '',
    this.landmarkName = '',
  });
}

class CountryMediaRegistry {
  static const Set<String> _availableAssetCodes = {
    'ae', 'ar', 'at', 'au', 'be', 'br', 'ca', 'ch', 'ci', 'cl',
    'cn', 'co', 'cz', 'de', 'dk', 'eg', 'es', 'et', 'fi', 'fr',
    'gb', 'gh', 'gr', 'hr', 'hu', 'id', 'ie', 'il', 'in', 'is',
    'it', 'jo', 'jp', 'ke', 'kr', 'ma', 'mx', 'my', 'ng', 'nl',
    'no', 'nz', 'pe', 'ph', 'pl', 'pt', 'qa', 'ro', 'rw', 'sa',
    'se', 'sg', 'sn', 'th', 'tr', 'tz', 'us', 'vn', 'za',
  };

  static const Map<String, CountryMediaData> _media = {
    // Ghana (Independence Arch / Black Star Gate in Accra)
    'GH': CountryMediaData(
      code: 'GH',
      assetPath: 'assets/landmarks/gh.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/4/46/Independence_Arch_Accra_Ghana.jpg',
      primaryNetwork: 'Vodafone',
      supportedNetworks: ['Vodafone Ghana', 'MTN Ghana', 'Telecel Ghana'],
      capitalOrCity: 'Accra',
      landmarkName: 'Independence Arch / Square',
      speed: '4G LTE / 5G Ready',
    ),
    // France (Eiffel Tower in Paris)
    'FR': CountryMediaData(
      code: 'FR',
      assetPath: 'assets/landmarks/fr.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/8/85/Tour_Eiffel_Wikimedia_Commons_%28cropped%29.jpg',
      primaryNetwork: 'Orange / SFR',
      supportedNetworks: ['Orange France', 'SFR', 'Bouygues Telecom', 'Free Mobile'],
      capitalOrCity: 'Paris',
      landmarkName: 'Eiffel Tower',
      speed: '4G LTE / 5G',
    ),
    // United States (Statue of Liberty & Manhattan, New York)
    'US': CountryMediaData(
      code: 'US',
      assetPath: 'assets/landmarks/us.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/a/a1/Statue_of_Liberty_7.jpg',
      primaryNetwork: 'AT&T / T-Mobile',
      supportedNetworks: ['AT&T', 'T-Mobile', 'Verizon Wireless'],
      capitalOrCity: 'New York City / Washington',
      landmarkName: 'Statue of Liberty',
      speed: '5G Ultra Wideband',
    ),
    // United Kingdom (Big Ben & Palace of Westminster, London)
    'GB': CountryMediaData(
      code: 'GB',
      assetPath: 'assets/landmarks/gb.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/9/93/Clock_Tower_-_Palace_of_Westminster%2C_London_-_May_2007.jpg',
      primaryNetwork: 'Vodafone / EE',
      supportedNetworks: ['Vodafone UK', 'EE', 'O2 UK', 'Three UK'],
      capitalOrCity: 'London',
      landmarkName: 'Big Ben & Westminster',
      speed: '5G Nationwide',
    ),
    // Germany (Brandenburg Gate, Berlin)
    'DE': CountryMediaData(
      code: 'DE',
      assetPath: 'assets/landmarks/de.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/a/a6/Brandenburger_Tor_abends.jpg',
      primaryNetwork: 'Telekom / Vodafone',
      supportedNetworks: ['Telekom Deutschland', 'Vodafone Germany', 'O2 Telefónica'],
      capitalOrCity: 'Berlin',
      landmarkName: 'Brandenburg Gate',
      speed: '5G Ultra Speed',
    ),
    // Italy (Colosseum, Rome)
    'IT': CountryMediaData(
      code: 'IT',
      assetPath: 'assets/landmarks/it.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/d/de/Colosseo_2020.jpg',
      primaryNetwork: 'TIM / Vodafone',
      supportedNetworks: ['TIM Italia', 'Vodafone Italia', 'WindTre', 'Iliad'],
      capitalOrCity: 'Rome',
      landmarkName: 'Colosseum',
      speed: '4G+ / 5G Ultra',
    ),
    // Spain (Sagrada Família, Barcelona / Madrid)
    'ES': CountryMediaData(
      code: 'ES',
      assetPath: 'assets/landmarks/es.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/e/ee/Sagrada_Familia_01.jpg',
      primaryNetwork: 'Movistar / Vodafone',
      supportedNetworks: ['Movistar', 'Vodafone España', 'Orange España', 'MásMóvil'],
      capitalOrCity: 'Madrid / Barcelona',
      landmarkName: 'Sagrada Família',
      speed: '4G LTE / 5G',
    ),
    // Canada (CN Tower, Toronto)
    'CA': CountryMediaData(
      code: 'CA',
      assetPath: 'assets/landmarks/ca.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/9/96/Toronto_-_ON_-_Toronto_Skyline.jpg',
      primaryNetwork: 'Rogers / Telus',
      supportedNetworks: ['Rogers', 'Telus Mobility', 'Bell Canada'],
      capitalOrCity: 'Toronto',
      landmarkName: 'CN Tower & Skyline',
      speed: '5G Nationwide',
    ),
    // Japan (Mount Fuji / Tokyo)
    'JP': CountryMediaData(
      code: 'JP',
      assetPath: 'assets/landmarks/jp.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/1/1b/080103_hakkai_fuji.jpg',
      primaryNetwork: 'NTT Docomo / SoftBank',
      supportedNetworks: ['NTT Docomo', 'SoftBank', 'KDDI au', 'Rakuten Mobile'],
      capitalOrCity: 'Tokyo',
      landmarkName: 'Mount Fuji',
      speed: '5G High Speed',
    ),
    // United Arab Emirates (Burj Khalifa, Dubai)
    'AE': CountryMediaData(
      code: 'AE',
      assetPath: 'assets/landmarks/ae.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/en/9/93/Burj_Khalifa.jpg',
      primaryNetwork: 'e& (Etisalat) / du',
      supportedNetworks: ['e& (Etisalat UAE)', 'du Telecom'],
      capitalOrCity: 'Dubai / Abu Dhabi',
      landmarkName: 'Burj Khalifa',
      speed: '5G Ultra Gigabit',
    ),
    // Nigeria (Lekki-Ikoyi Link Bridge, Lagos)
    'NG': CountryMediaData(
      code: 'NG',
      assetPath: 'assets/landmarks/ng.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/6/6f/Lekki_Ikoyi_Bridge%2C_Lagos.jpg',
      primaryNetwork: 'MTN / Airtel',
      supportedNetworks: ['MTN Nigeria', 'Airtel Nigeria', 'Glo Mobile', '9mobile'],
      capitalOrCity: 'Lagos / Abuja',
      landmarkName: 'Lekki-Ikoyi Bridge',
      speed: '4G LTE / 5G',
    ),
    // South Africa (Table Mountain, Cape Town)
    'ZA': CountryMediaData(
      code: 'ZA',
      assetPath: 'assets/landmarks/za.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/e/ec/Table_Mountain_Dusk_Panorama_Camps_Bay_Cape_Town_South_Africa.jpg',
      primaryNetwork: 'Vodacom / MTN',
      supportedNetworks: ['Vodacom', 'MTN South Africa', 'Telkom', 'Cell C'],
      capitalOrCity: 'Cape Town / Johannesburg',
      landmarkName: 'Table Mountain',
      speed: '4G LTE / 5G',
    ),
    // Kenya (Nairobi Skyline)
    'KE': CountryMediaData(
      code: 'KE',
      assetPath: 'assets/landmarks/ke.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/7/77/Nairobi_Skyline.jpg',
      primaryNetwork: 'Safaricom / Airtel',
      supportedNetworks: ['Safaricom 5G', 'Airtel Kenya', 'Telkom Kenya'],
      capitalOrCity: 'Nairobi',
      landmarkName: 'Nairobi National Skyline',
      speed: '4G LTE / 5G',
    ),
    // Egypt (Great Pyramids of Giza, Cairo)
    'EG': CountryMediaData(
      code: 'EG',
      assetPath: 'assets/landmarks/eg.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/a/af/All_Gizah_Pyramids.jpg',
      primaryNetwork: 'Vodafone / Orange',
      supportedNetworks: ['Vodafone Egypt', 'Orange Egypt', 'Etisalat Misr', 'WE'],
      capitalOrCity: 'Cairo',
      landmarkName: 'Great Pyramids of Giza',
      speed: '4G LTE Super',
    ),
    // India (Taj Mahal, Agra / New Delhi)
    'IN': CountryMediaData(
      code: 'IN',
      assetPath: 'assets/landmarks/in.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/d/da/Taj-Mahal.jpg',
      primaryNetwork: 'Jio / Airtel',
      supportedNetworks: ['Reliance Jio', 'Bharti Airtel', 'Vi (Vodafone Idea)'],
      capitalOrCity: 'New Delhi',
      landmarkName: 'Taj Mahal',
      speed: '5G True Gigabit',
    ),
    // China (Great Wall of China, Beijing)
    'CN': CountryMediaData(
      code: 'CN',
      assetPath: 'assets/landmarks/cn.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/2/23/The_Great_Wall_of_China_at_Jinshanling-edit.jpg',
      primaryNetwork: 'China Mobile / China Unicom',
      supportedNetworks: ['China Mobile', 'China Unicom', 'China Telecom'],
      capitalOrCity: 'Beijing / Shanghai',
      landmarkName: 'Great Wall of China',
      speed: '5G Ultra Speed',
    ),
    // Brazil (Christ the Redeemer, Rio de Janeiro)
    'BR': CountryMediaData(
      code: 'BR',
      assetPath: 'assets/landmarks/br.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/4/4f/Christ_the_Redeemer_-_Rio_de_Janeiro%2C_Brazil.jpg',
      primaryNetwork: 'Vivo / Claro',
      supportedNetworks: ['Vivo', 'Claro Brasil', 'TIM Brasil'],
      capitalOrCity: 'Rio de Janeiro / São Paulo',
      landmarkName: 'Christ the Redeemer',
      speed: '4G LTE / 5G',
    ),
    // Australia (Sydney Opera House)
    'AU': CountryMediaData(
      code: 'AU',
      assetPath: 'assets/landmarks/au.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/4/40/Sydney_Opera_House_Sails.jpg',
      primaryNetwork: 'Telstra / Optus',
      supportedNetworks: ['Telstra', 'Optus', 'Vodafone Australia'],
      capitalOrCity: 'Sydney',
      landmarkName: 'Sydney Opera House',
      speed: '5G Ultra Speed',
    ),
    // Turkey (Hagia Sophia / Istanbul)
    'TR': CountryMediaData(
      code: 'TR',
      assetPath: 'assets/landmarks/tr.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/2/22/Hagia_Sophia_Mars_2013.jpg',
      primaryNetwork: 'Turkcell / Vodafone',
      supportedNetworks: ['Turkcell', 'Vodafone Türkiye', 'Türk Telekom'],
      capitalOrCity: 'Istanbul',
      landmarkName: 'Hagia Sophia',
      speed: '4.5G Super LTE',
    ),
    // Singapore (Marina Bay Sands)
    'SG': CountryMediaData(
      code: 'SG',
      assetPath: 'assets/landmarks/sg.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/f/f9/Marina_Bay_Sands_in_the_evening_-_20101120.jpg',
      primaryNetwork: 'Singtel / StarHub',
      supportedNetworks: ['Singtel', 'StarHub', 'M1', 'SIMBA'],
      capitalOrCity: 'Singapore',
      landmarkName: 'Marina Bay Sands',
      speed: '5G Standalone',
    ),
    // Thailand (Wat Arun, Bangkok)
    'TH': CountryMediaData(
      code: 'TH',
      assetPath: 'assets/landmarks/th.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/8/87/Wat_Arun_sunset.jpg',
      primaryNetwork: 'AIS / TrueMove H',
      supportedNetworks: ['AIS 5G', 'TrueMove H', 'dtac'],
      capitalOrCity: 'Bangkok',
      landmarkName: 'Wat Arun Temple of Dawn',
      speed: '5G Nationwide',
    ),
    // Netherlands (Canals of Amsterdam)
    'NL': CountryMediaData(
      code: 'NL',
      assetPath: 'assets/landmarks/nl.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/0/03/Amsterdam_Canal_at_Sunset.jpg',
      primaryNetwork: 'KPN / Vodafone',
      supportedNetworks: ['KPN', 'VodafoneZiggo', 'Odido'],
      capitalOrCity: 'Amsterdam',
      landmarkName: 'Amsterdam Historic Canals',
      speed: '5G High Speed',
    ),
    // Switzerland (Matterhorn, Alps)
    'CH': CountryMediaData(
      code: 'CH',
      assetPath: 'assets/landmarks/ch.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/6/60/Matterhorn_from_Domh%C3%BCtte_-_2010-08-11.jpg',
      primaryNetwork: 'Swisscom / Sunrise',
      supportedNetworks: ['Swisscom', 'Sunrise', 'Salt'],
      capitalOrCity: 'Zurich / Geneva',
      landmarkName: 'Matterhorn Alpine Peak',
      speed: '5G Ultra Speed',
    ),
    // South Korea (Gyeongbokgung Palace, Seoul)
    'KR': CountryMediaData(
      code: 'KR',
      assetPath: 'assets/landmarks/kr.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/d/df/Gyeongbokgung-Geunjeongjeon.jpg',
      primaryNetwork: 'SK Telecom / KT',
      supportedNetworks: ['SK Telecom', 'KT', 'LG U+'],
      capitalOrCity: 'Seoul',
      landmarkName: 'Gyeongbokgung Palace',
      speed: '5G Ultra Gigabit',
    ),
    // Saudi Arabia (Kingdom Centre, Riyadh)
    'SA': CountryMediaData(
      code: 'SA',
      assetPath: 'assets/landmarks/sa.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/3/3d/Kingdom_Centre_Riyadh.jpg',
      primaryNetwork: 'stc / Mobily',
      supportedNetworks: ['stc', 'Mobily', 'Zain KSA'],
      capitalOrCity: 'Riyadh',
      landmarkName: 'Kingdom Centre Tower',
      speed: '5G High Speed',
    ),
    // Mexico (Chichen Itza, Yucatan / Mexico City)
    'MX': CountryMediaData(
      code: 'MX',
      assetPath: 'assets/landmarks/mx.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/5/51/Chichen_Itza_3.jpg',
      primaryNetwork: 'Telcel / AT&T',
      supportedNetworks: ['Telcel', 'AT&T Mexico', 'Movistar'],
      capitalOrCity: 'Mexico City',
      landmarkName: 'El Castillo, Chichen Itza',
      speed: '4.5G / 5G',
    ),
    // Portugal (Belém Tower, Lisbon)
    'PT': CountryMediaData(
      code: 'PT',
      assetPath: 'assets/landmarks/pt.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/6/65/Torre_Bel%C3%A9m_April_2009-4a.jpg',
      primaryNetwork: 'MEO / Vodafone',
      supportedNetworks: ['MEO', 'Vodafone Portugal', 'NOS'],
      capitalOrCity: 'Lisbon',
      landmarkName: 'Belém Tower',
      speed: '5G Ultra Speed',
    ),
    // Greece (Parthenon, Acropolis of Athens)
    'GR': CountryMediaData(
      code: 'GR',
      assetPath: 'assets/landmarks/gr.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/d/da/The_Parthenon_in_Athens.jpg',
      primaryNetwork: 'Cosmote / Vodafone',
      supportedNetworks: ['Cosmote', 'Vodafone Greece', 'Nova'],
      capitalOrCity: 'Athens',
      landmarkName: 'The Parthenon',
      speed: '4G LTE / 5G',
    ),
    // Sweden (Gamla Stan, Stockholm)
    'SE': CountryMediaData(
      code: 'SE',
      assetPath: 'assets/landmarks/se.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/7/74/Stortorget_Gamla_Stan_Stockholm.jpg',
      primaryNetwork: 'Telia / Tele2',
      supportedNetworks: ['Telia', 'Tele2', 'Telenor', 'Tre'],
      capitalOrCity: 'Stockholm',
      landmarkName: 'Gamla Stan Old Town',
      speed: '5G Ultra Speed',
    ),
    // Norway (Geirangerfjord / Oslo)
    'NO': CountryMediaData(
      code: 'NO',
      assetPath: 'assets/landmarks/no.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/4/46/Geirangerfjord_.jpg',
      primaryNetwork: 'Telenor / Telia',
      supportedNetworks: ['Telenor Norge', 'Telia Norge', 'Ice'],
      capitalOrCity: 'Oslo',
      landmarkName: 'Geirangerfjord Fjord',
      speed: '5G Nationwide',
    ),
    // Denmark (Nyhavn, Copenhagen)
    'DK': CountryMediaData(
      code: 'DK',
      assetPath: 'assets/landmarks/dk.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/b/b3/Nyhavn_Copenhagen.jpg',
      primaryNetwork: 'TDC / Telenor',
      supportedNetworks: ['TDC Net', 'Telenor Denmark', 'Telia', '3 Denmark'],
      capitalOrCity: 'Copenhagen',
      landmarkName: 'Nyhavn Waterfront',
      speed: '5G Ultra Speed',
    ),
    // Finland (Helsinki Cathedral)
    'FI': CountryMediaData(
      code: 'FI',
      assetPath: 'assets/landmarks/fi.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/e/ec/Helsinki_Cathedral.jpg',
      primaryNetwork: 'Elisa / Telia',
      supportedNetworks: ['Elisa', 'Telia Finland', 'DNA'],
      capitalOrCity: 'Helsinki',
      landmarkName: 'Helsinki Cathedral',
      speed: '5G Nationwide',
    ),
    // Belgium (Atomium, Brussels)
    'BE': CountryMediaData(
      code: 'BE',
      assetPath: 'assets/landmarks/be.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/6/67/The_Atomium_during_civil_twilight.jpg',
      primaryNetwork: 'Proximus / Orange',
      supportedNetworks: ['Proximus', 'Orange Belgium', 'Base'],
      capitalOrCity: 'Brussels',
      landmarkName: 'The Atomium',
      speed: '5G Ultra Speed',
    ),
    // Austria (Schönbrunn Palace, Vienna)
    'AT': CountryMediaData(
      code: 'AT',
      assetPath: 'assets/landmarks/at.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/c/c9/Wien_-_Schloss_Sch%C3%B6nbrunn.JPG',
      primaryNetwork: 'A1 / Magenta',
      supportedNetworks: ['A1 Telekom Austria', 'Magenta Telekom', 'Drei'],
      capitalOrCity: 'Vienna',
      landmarkName: 'Schönbrunn Palace',
      speed: '5G High Speed',
    ),
    // Ireland (Cliffs of Moher / Dublin)
    'IE': CountryMediaData(
      code: 'IE',
      assetPath: 'assets/landmarks/ie.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/b/b3/Cliffs_of_Moher.jpg',
      primaryNetwork: 'Vodafone / Three',
      supportedNetworks: ['Vodafone Ireland', 'Three Ireland', 'Eir'],
      capitalOrCity: 'Dublin',
      landmarkName: 'Cliffs of Moher',
      speed: '5G Nationwide',
    ),
    // Indonesia (Borobudur, Java / Bali)
    'ID': CountryMediaData(
      code: 'ID',
      assetPath: 'assets/landmarks/id.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/8/8c/Borobudur-Nothwest-view.jpg',
      primaryNetwork: 'Telkomsel / Indosat',
      supportedNetworks: ['Telkomsel', 'Indosat Ooredoo', 'XL Axiata'],
      capitalOrCity: 'Jakarta / Bali',
      landmarkName: 'Borobudur Temple',
      speed: '4G LTE / 5G',
    ),
    // Malaysia (Petronas Towers, Kuala Lumpur)
    'MY': CountryMediaData(
      code: 'MY',
      assetPath: 'assets/landmarks/my.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/8/85/Petronas_Twin_Towers.jpg',
      primaryNetwork: 'CelcomDigi / Maxis',
      supportedNetworks: ['CelcomDigi', 'Maxis', 'U Mobile'],
      capitalOrCity: 'Kuala Lumpur',
      landmarkName: 'Petronas Twin Towers',
      speed: '5G High Speed',
    ),
    // Vietnam (Ha Long Bay / Hanoi)
    'VN': CountryMediaData(
      code: 'VN',
      assetPath: 'assets/landmarks/vn.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/d/df/Ha_Long_Bay.jpg',
      primaryNetwork: 'Viettel / Vinaphone',
      supportedNetworks: ['Viettel', 'Vinaphone', 'MobiFone'],
      capitalOrCity: 'Hanoi / Da Nang',
      landmarkName: 'Hạ Long Bay',
      speed: '4G LTE / 5G',
    ),
    // Philippines (Chocolate Hills / Manila)
    'PH': CountryMediaData(
      code: 'PH',
      assetPath: 'assets/landmarks/ph.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/7/74/Chocolate_Hills_Bohol.jpg',
      primaryNetwork: 'Globe / Smart',
      supportedNetworks: ['Globe Telecom', 'Smart Communications', 'DITO'],
      capitalOrCity: 'Manila',
      landmarkName: 'Chocolate Hills',
      speed: '4G LTE / 5G',
    ),
    // New Zealand (Milford Sound / Auckland)
    'NZ': CountryMediaData(
      code: 'NZ',
      assetPath: 'assets/landmarks/nz.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/8/8c/Milford_Sound_Fiordland_New_Zealand.jpg',
      primaryNetwork: 'One NZ / Spark',
      supportedNetworks: ['One NZ (Vodafone)', 'Spark NZ', '2degrees'],
      capitalOrCity: 'Auckland / Wellington',
      landmarkName: 'Milford Sound',
      speed: '5G Nationwide',
    ),
    // Argentina (Obelisco de Buenos Aires)
    'AR': CountryMediaData(
      code: 'AR',
      assetPath: 'assets/landmarks/ar.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/9/90/Obelisco_Buenos_Aires.jpg',
      primaryNetwork: 'Claro / Movistar',
      supportedNetworks: ['Claro', 'Movistar', 'Personal'],
      capitalOrCity: 'Buenos Aires',
      landmarkName: 'Obelisco de Buenos Aires',
      speed: '4G LTE High-Speed',
    ),
    // Colombia (Cartagena Old Town / Bogotá)
    'CO': CountryMediaData(
      code: 'CO',
      assetPath: 'assets/landmarks/co.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/9/9a/Cartagena_de_Indias_street.jpg',
      primaryNetwork: 'Claro / Tigo',
      supportedNetworks: ['Claro Colombia', 'Tigo', 'Movistar', 'WOM'],
      capitalOrCity: 'Bogotá / Medellín',
      landmarkName: 'Cartagena Walled City',
      speed: '4G LTE / 5G',
    ),
    // Peru (Machu Picchu)
    'PE': CountryMediaData(
      code: 'PE',
      assetPath: 'assets/landmarks/pe.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/e/eb/Machu_Picchu%2C_Peru.jpg',
      primaryNetwork: 'Claro / Movistar',
      supportedNetworks: ['Claro Peru', 'Movistar', 'Entel'],
      capitalOrCity: 'Lima / Cusco',
      landmarkName: 'Machu Picchu Sanctuary',
      speed: '4G LTE / 5G',
    ),
    // Chile (Torres del Paine / Santiago)
    'CL': CountryMediaData(
      code: 'CL',
      assetPath: 'assets/landmarks/cl.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/6/6e/Torres_del_Paine.jpg',
      primaryNetwork: 'Entel / WOM',
      supportedNetworks: ['Entel Chile', 'WOM', 'Movistar', 'Claro'],
      capitalOrCity: 'Santiago',
      landmarkName: 'Torres del Paine Peaks',
      speed: '5G High Speed',
    ),
    // Morocco (Koutoubia Mosque, Marrakech)
    'MA': CountryMediaData(
      code: 'MA',
      assetPath: 'assets/landmarks/ma.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/8/87/Koutoubia_Mosque_Marrakech.jpg',
      primaryNetwork: 'Maroc Telecom / Orange',
      supportedNetworks: ['Maroc Telecom', 'Orange Maroc', 'inwi'],
      capitalOrCity: 'Rabat / Marrakech',
      landmarkName: 'Koutoubia Mosque',
      speed: '4G LTE High-Speed',
    ),
    // Tanzania (Mount Kilimanjaro)
    'TZ': CountryMediaData(
      code: 'TZ',
      assetPath: 'assets/landmarks/tz.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/9/91/Mount_Kilimanjaro.jpg',
      primaryNetwork: 'Vodacom / Airtel',
      supportedNetworks: ['Vodacom Tanzania', 'Airtel', 'Tigo'],
      capitalOrCity: 'Dodoma / Dar es Salaam',
      landmarkName: 'Mount Kilimanjaro',
      speed: '4G LTE / 5G',
    ),
    // Rwanda (Kigali City)
    'RW': CountryMediaData(
      code: 'RW',
      assetPath: 'assets/landmarks/rw.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/f/f6/Kigali_convention_center.jpg',
      primaryNetwork: 'MTN / Airtel',
      supportedNetworks: ['MTN Rwanda', 'Airtel Rwanda'],
      capitalOrCity: 'Kigali',
      landmarkName: 'Kigali Convention Center',
      speed: '4G LTE / 5G Ready',
    ),
    // Ethiopia (Lalibela Rock Churches)
    'ET': CountryMediaData(
      code: 'ET',
      assetPath: 'assets/landmarks/et.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/7/77/Bet_Giyorgis_Lalibela.jpg',
      primaryNetwork: 'Ethio Telecom / Safaricom',
      supportedNetworks: ['Ethio Telecom', 'Safaricom Telecommunications Ethiopia'],
      capitalOrCity: 'Addis Ababa',
      landmarkName: 'Rock-Hewn Churches of Lalibela',
      speed: '4G LTE / 5G',
    ),
    // Côte d'Ivoire (Basilica of Our Lady of Peace, Yamoussoukro)
    'CI': CountryMediaData(
      code: 'CI',
      assetPath: 'assets/landmarks/ci.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/0/05/Basilique_Notre-Dame_de_la_Paix.jpg',
      primaryNetwork: 'Orange / MTN',
      supportedNetworks: ['Orange Côte d\'Ivoire', 'MTN CI', 'Moov Africa'],
      capitalOrCity: 'Abidjan / Yamoussoukro',
      landmarkName: 'Basilica of Our Lady of Peace',
      speed: '4G LTE / 5G Ready',
    ),
    // Senegal (African Renaissance Monument, Dakar)
    'SN': CountryMediaData(
      code: 'SN',
      assetPath: 'assets/landmarks/sn.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/5/50/Monument_de_la_Renaissance_africaine.jpg',
      primaryNetwork: 'Orange / Free',
      supportedNetworks: ['Orange Sénégal', 'Free Sénégal', 'Expresso'],
      capitalOrCity: 'Dakar',
      landmarkName: 'African Renaissance Monument',
      speed: '4G LTE / 5G',
    ),
    // Qatar (Museum of Islamic Art, Doha)
    'QA': CountryMediaData(
      code: 'QA',
      assetPath: 'assets/landmarks/qa.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/d/d3/Museum_of_Islamic_Art_Doha.jpg',
      primaryNetwork: 'Ooredoo / Vodafone',
      supportedNetworks: ['Ooredoo Qatar', 'Vodafone Qatar'],
      capitalOrCity: 'Doha',
      landmarkName: 'Museum of Islamic Art',
      speed: '5G Gigabit Speed',
    ),
    // Israel (Western Wall, Jerusalem / Tel Aviv)
    'IL': CountryMediaData(
      code: 'IL',
      assetPath: 'assets/landmarks/il.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/e/ee/Western_Wall_Jerusalem.jpg',
      primaryNetwork: 'Partner / Cellcom',
      supportedNetworks: ['Partner', 'Cellcom', 'Pelephone'],
      capitalOrCity: 'Jerusalem / Tel Aviv',
      landmarkName: 'Western Wall',
      speed: '5G Nationwide',
    ),
    // Jordan (Petra Treasury)
    'JO': CountryMediaData(
      code: 'JO',
      assetPath: 'assets/landmarks/jo.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/2/2f/Al_Khazneh_Petra_edit.jpg',
      primaryNetwork: 'Zain / Orange',
      supportedNetworks: ['Zain Jordan', 'Orange Jordan', 'Umniah'],
      capitalOrCity: 'Amman',
      landmarkName: 'The Treasury, Petra',
      speed: '4G LTE / 5G',
    ),
    // Iceland (Hallgrímskirkja, Reykjavik)
    'IS': CountryMediaData(
      code: 'IS',
      assetPath: 'assets/landmarks/is.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/1/11/Hallgrimskirkja.jpg',
      primaryNetwork: 'Síminn / Vodafone',
      supportedNetworks: ['Síminn', 'Vodafone Iceland', 'Nova'],
      capitalOrCity: 'Reykjavik',
      landmarkName: 'Hallgrímskirkja Church',
      speed: '5G Ultra Speed',
    ),
    // Czech Republic (Charles Bridge, Prague)
    'CZ': CountryMediaData(
      code: 'CZ',
      assetPath: 'assets/landmarks/cz.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/8/8c/Charles_Bridge_Prague.jpg',
      primaryNetwork: 'T-Mobile / O2',
      supportedNetworks: ['T-Mobile Czech Republic', 'O2', 'Vodafone Czech Republic'],
      capitalOrCity: 'Prague',
      landmarkName: 'Charles Bridge',
      speed: '5G High Speed',
    ),
    // Hungary (Hungarian Parliament Building, Budapest)
    'HU': CountryMediaData(
      code: 'HU',
      assetPath: 'assets/landmarks/hu.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/7/7b/Hungarian_Parliament_Building.jpg',
      primaryNetwork: 'Magyar Telekom / Yettel',
      supportedNetworks: ['Magyar Telekom', 'Yettel Hungary', 'Vodafone Hungary'],
      capitalOrCity: 'Budapest',
      landmarkName: 'Parliament Building',
      speed: '5G High Speed',
    ),
    // Poland (Royal Castle, Warsaw)
    'PL': CountryMediaData(
      code: 'PL',
      assetPath: 'assets/landmarks/pl.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/3/36/Royal_Castle_Warsaw.jpg',
      primaryNetwork: 'Orange / Play',
      supportedNetworks: ['Orange Polska', 'Play', 'Plus', 'T-Mobile Polska'],
      capitalOrCity: 'Warsaw',
      landmarkName: 'Royal Castle & Old Town',
      speed: '5G Ultra Speed',
    ),
    // Romania (Bran Castle, Transylvania / Bucharest)
    'RO': CountryMediaData(
      code: 'RO',
      assetPath: 'assets/landmarks/ro.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/c/c9/Bran_Castle.jpg',
      primaryNetwork: 'Orange / Vodafone',
      supportedNetworks: ['Orange Romania', 'Vodafone Romania', 'Digi Mobil'],
      capitalOrCity: 'Bucharest',
      landmarkName: 'Bran Castle',
      speed: '5G High Speed',
    ),
    // Croatia (Dubrovnik Old Town Walls)
    'HR': CountryMediaData(
      code: 'HR',
      assetPath: 'assets/landmarks/hr.jpg',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/3/34/Dubrovnik_Old_Town.jpg',
      primaryNetwork: 'Hrvatski Telekom / A1',
      supportedNetworks: ['Hrvatski Telekom', 'A1 Hrvatska', 'Telemach'],
      capitalOrCity: 'Zagreb / Dubrovnik',
      landmarkName: 'Dubrovnik Old Town',
      speed: '5G Ultra Speed',
    ),
  };

  static String _resolveRegionalAsset(String code) {
    // West Africa
    if (const {'BJ', 'TG', 'BF', 'NE', 'ML', 'SL', 'LR', 'GN', 'GM', 'CV', 'GW'}.contains(code)) {
      return 'assets/landmarks/gh.jpg';
    }
    // East Africa
    if (const {'UG', 'SO', 'BI', 'DJ', 'ER', 'SS', 'SC', 'MU', 'KM', 'MG'}.contains(code)) {
      return 'assets/landmarks/ke.jpg';
    }
    // Southern Africa
    if (const {'BW', 'NA', 'LS', 'SZ', 'MW', 'MZ', 'ZW', 'ZM', 'AO'}.contains(code)) {
      return 'assets/landmarks/za.jpg';
    }
    // Central Africa
    if (const {'CM', 'CD', 'CG', 'GA', 'GQ', 'CF', 'TD', 'ST'}.contains(code)) {
      return 'assets/landmarks/rw.jpg';
    }
    // North Africa
    if (const {'DZ', 'TN', 'LY', 'SD', 'MR'}.contains(code)) {
      return 'assets/landmarks/eg.jpg';
    }
    // Western / Central Europe
    if (const {'LU', 'MC', 'AD', 'LI', 'SM', 'VA', 'MT', 'CY'}.contains(code)) {
      return 'assets/landmarks/fr.jpg';
    }
    // Eastern / Baltic Europe
    if (const {'EE', 'LV', 'LT', 'SK', 'SI', 'BG', 'MD', 'UA', 'BY', 'RS', 'BA', 'ME', 'MK', 'AL', 'XK'}.contains(code)) {
      return 'assets/landmarks/pl.jpg';
    }
    // South / Central America
    if (const {'EC', 'BO', 'UY', 'PY', 'VE', 'CR', 'PA', 'GT', 'HN', 'SV', 'NI', 'GY', 'SR'}.contains(code)) {
      return 'assets/landmarks/co.jpg';
    }
    // Middle East
    if (const {'KW', 'OM', 'BH', 'LB', 'IQ', 'YE', 'SY'}.contains(code)) {
      return 'assets/landmarks/ae.jpg';
    }
    // East / Southeast Asia
    if (const {'TW', 'HK', 'MO', 'KH', 'LA', 'MM', 'BN', 'MN', 'KP'}.contains(code)) {
      return 'assets/landmarks/sg.jpg';
    }
    // South Asia
    if (const {'PK', 'BD', 'LK', 'NP', 'BT', 'MV', 'AF'}.contains(code)) {
      return 'assets/landmarks/in.jpg';
    }
    // Caribbean
    if (const {'JM', 'TT', 'BB', 'BS', 'CU', 'DO', 'HT', 'PR', 'AG', 'DM', 'GD', 'KN', 'LC', 'VC'}.contains(code)) {
      return 'assets/landmarks/default.jpg';
    }
    // Default world landmark
    return 'assets/landmarks/default.jpg';
  }

  static CountryMediaData getMedia(String countryCode, {String countryName = ''}) {
    final code = countryCode.toUpperCase().trim();
    if (_media.containsKey(code)) {
      return _media[code]!;
    }

    final lowerCode = code.toLowerCase();
    final assetPath = _availableAssetCodes.contains(lowerCode)
        ? 'assets/landmarks/$lowerCode.jpg'
        : _resolveRegionalAsset(code);

    final displayCity = countryName.isNotEmpty ? countryName : 'Global Destination';

    return CountryMediaData(
      code: code,
      assetPath: assetPath,
      imageUrl: '',
      primaryNetwork: 'Vodafone / Tier 1 Partner',
      supportedNetworks: [
        'Vodafone Global Partner',
        'Tier 1 Local Carrier',
        'High-Speed Roaming Network'
      ],
      capitalOrCity: displayCity,
      landmarkName: '$displayCity Iconic Landmark',
      speed: '4G LTE / 5G High-Speed',
    );
  }
}
