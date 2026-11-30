import React, { useEffect, useState } from 'react';
import { getBalance, topUp, getTransactions } from '../api/wallet';

const Wallet = () => {
  const [balance, setBalance] = useState(0);
  const [transactions, setTransactions] = useState([]);
  const [topUpAmount, setTopUpAmount] = useState('');
  const [loading, setLoading] = useState(true);
  const [topUpLoading, setTopUpLoading] = useState(false);

  useEffect(() => {
    const fetchData = async () => {
      try {
        const [balanceRes, transactionsRes] = await Promise.all([
          getBalance(),
          getTransactions()
        ]);
        if (balanceRes.success) setBalance(balanceRes.data.balance);
        if (transactionsRes.success) setTransactions(transactionsRes.data);
      } catch (error) {
        console.error('Failed to fetch wallet data:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchData();
  }, []);

  const handleTopUp = async (e) => {
    e.preventDefault();
    if (!topUpAmount || parseFloat(topUpAmount) <= 0) return;

    setTopUpLoading(true);
    try {
      const response = await topUp(parseFloat(topUpAmount));
      if (response.success) {
        setBalance(response.data.balance);
        setTopUpAmount('');
        // Refresh transactions
        const transactionsRes = await getTransactions();
        if (transactionsRes.success) setTransactions(transactionsRes.data);
      }
    } catch (error) {
      console.error('Failed to top up:', error);
      alert('Failed to top up wallet');
    } finally {
      setTopUpLoading(false);
    }
  };

  if (loading) {
    return <div className="p-4">Loading...</div>;
  }

  return (
    <div className="p-4">
      <h2 className="text-2xl font-bold text-gray-800 mb-6">Wallet</h2>

      <div className="bg-gradient-to-r from-primary to-green-600 rounded-lg shadow-lg p-6 text-white mb-6">
        <p className="text-sm opacity-90">Current Balance</p>
        <p className="text-4xl font-bold mt-2">ETB {Number(balance).toFixed(2)}</p>
        <p className="text-xs opacity-90 mt-3">One wallet for all your NFC cards.</p>
      </div>

      <div className="bg-white rounded-lg shadow p-6 mb-6">
        <h3 className="font-semibold text-lg mb-4">Top Up Wallet</h3>
        <form onSubmit={handleTopUp}>
          <div className="flex gap-2 mb-3">
            {[50, 100, 200].map((amount) => (
              <button
                key={amount}
                type="button"
                onClick={() => setTopUpAmount(String(amount))}
                className="flex-1 border border-primary text-primary py-2 rounded-lg text-sm font-semibold hover:bg-green-50"
              >
                ETB {amount}
              </button>
            ))}
          </div>
          <div className="flex gap-2">
            <input
              type="number"
              value={topUpAmount}
              onChange={(e) => setTopUpAmount(e.target.value)}
              className="flex-1 px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
              placeholder="Amount in ETB"
              min="1"
              step="0.01"
              required
            />
            <button
              type="submit"
              disabled={topUpLoading}
              className="bg-primary text-white px-6 py-2 rounded-lg hover:bg-green-700 transition-colors disabled:bg-gray-400"
            >
              {topUpLoading ? 'Processing...' : 'Top Up'}
            </button>
          </div>
        </form>
        <p className="text-xs text-gray-500 mt-3">
          Demo top-up only. Chapa payment integration is pending.
        </p>
      </div>

      <div className="bg-white rounded-lg shadow p-6">
        <h3 className="font-semibold text-lg mb-4">Transaction History</h3>
        {transactions.length === 0 ? (
          <p className="text-gray-500">No transactions yet</p>
        ) : (
          <div className="space-y-3">
            {transactions.map((tx) => (
              <div key={tx._id} className="flex justify-between items-center py-2 border-b border-gray-100 last:border-0">
                <div>
                  <p className="font-medium text-gray-800">{tx.description}</p>
                  <p className="text-xs text-gray-500">{new Date(tx.createdAt).toLocaleString()}</p>
                </div>
                <span className={`font-semibold whitespace-nowrap ${tx.type === 'credit' ? 'text-green-600' : 'text-red-600'}`}>
                  {tx.type === 'credit' ? '+' : '-'}ETB {Number(tx.amount).toFixed(2)}
                </span>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
};

export default Wallet;
