export default async function handler(req, res) {
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  const { to, subject, filename, pdfBase64, sender } = req.body || {};
  if (!Array.isArray(to) || to.length === 0 || !pdfBase64) {
    return res.status(400).json({ error: 'Destinataires ou PDF manquants' });
  }

  const r = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${process.env.RESEND_API_KEY}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      from: 'Flight Report <onboarding@resend.dev>',
      to,
      subject,
      html: `<p>Veuillez trouver ci-joint le Flight Report transmis par <strong>${sender || 'REP/DEX'}</strong>.</p>`,
      attachments: [
        {
          filename: filename || 'FlightReport.pdf',
          content: pdfBase64,
        },
      ],
    }),
  });

  if (!r.ok) {
    const err = await r.text();
    return res.status(502).json({ error: err });
  }

  return res.status(200).json({ ok: true });
}