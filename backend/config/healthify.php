<?php

/*
| Pengaturan push notification Healthify (Fase 4, PRD bagian 8).
*/

return [

    /*
    | N2: dosis yang belum ditandai sekian menit setelah jadwal dianggap
    | terlewat (missed) lalu pendamping diberi tahu. PRD: 30 menit.
    | Untuk rekaman demo boleh diperkecil di .env, mis. 2.
    */
    'medication_missed_after_minutes' => (int) env('MEDICATION_MISSED_AFTER_MINUTES', 30),

    /*
    | N3: jarak antar-pengingat minum air (PRD FR-7.1: tiap 2 jam).
    */
    'water_reminder_interval_minutes' => 120,

    /*
    | N3: pengingat yang terlambat lebih dari ini (scheduler sempat mati)
    | tidak dikirim lagi.
    */
    'water_reminder_grace_minutes' => 30,

    /*
    | N5: jeda minimal notifikasi "Kamu disalip" ke orang yang sama di
    | tantangan yang sama, agar tidak terus berbunyi saat saling menyalip.
    */
    'overtaken_cooldown_minutes' => 60,

];
