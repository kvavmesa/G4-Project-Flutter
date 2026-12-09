import 'dotenv/config';
import { createApp } from './src/app.js';

const port = Number(process.env.PORT || 3000);
const app = createApp();

app.listen(port, () => {
  console.log(`MYBANK Interbank Gateway listening on http://localhost:${port}`);
});
