async function test() {
  try {
    let auth = await fetch('http://localhost:5000/api/auth/login', {
      method: 'POST', headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({ email: 'admin@iugb.edu.ci', password: 'admin' })
    });
    if (!auth.ok) {
      auth = await fetch('http://localhost:5000/api/auth/login', {
        method: 'POST', headers: {'Content-Type': 'application/json'},
        body: JSON.stringify({ email: 'admin@iugb.info', password: 'password' })
      });
    }
    const authData = await auth.json();
    const token = authData.token;
    console.log("Logged in!");
    
    const res = await fetch('http://localhost:5000/api/orders', {
      headers: { Authorization: `Bearer ${token}` }
    });
    const data = await res.json();
    if (!res.ok) throw new Error(JSON.stringify(data));
    console.log("Success! Found", data.orders.length, "orders");
  } catch(e) {
    console.error("Error:", e.message);
  }
}
test();
