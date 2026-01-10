export default function Home({ message }) {
  return (
    <div className="min-h-screen flex items-center justify-center bg-gray-100">
      <div className="text-center">
        <h1 className="text-4xl font-bold text-gray-900 mb-4">STS Gem</h1>
        <p className="text-gray-600">{message}</p>
      </div>
    </div>
  )
}
